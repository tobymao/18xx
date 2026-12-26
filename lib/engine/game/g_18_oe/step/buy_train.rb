# frozen_string_literal: true

require_relative '../../../step/buy_train'
require_relative 'skip_abbreviated_round'

module Engine
  module Game
    module G18OE
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          prepend SkipAbbreviatedRound

          def actions(entity)
            actions = super
            return actions if entity != current_entity

            actions -= ['sell_shares']
            actions += ['choose'] if forced_national?(entity) || insolvency?(entity)
            unless scrappable_trains(entity).empty?
              actions += ['pass'] if actions.empty?
              actions += ['scrap_train']
            end
            actions
          end

          def setup
            super
            @train_bought = false
          end

          def scrappable_trains(entity)
            return [] if @train_bought || @game.national?(entity)

            entity.trains.select { |train| @game.pullman?(train) && !@game.minor_m_pullman?(train) }
          end

          def scrap_header_text
            'Pullman to Discard'
          end

          def scrap_button_text(_train)
            'Discard'
          end

          def process_scrap_train(action)
            entity = action.entity
            train = action.train
            raise GameError, "#{entity.name} cannot discard #{train.name}" unless scrappable_trains(entity).include?(train)

            @game.discard_pullman!(entity, train)
          end

          def can_sell?(_entity, _bundle)
            false
          end

          def show_president_contributions?(entity, shell = nil)
            super && !forced_national?(entity) && !insolvency?(entity)
          end

          def cheapest_train_price(entity)
            @depot.min_depot_price(entity)
          end

          def forced_national?(entity)
            @game.forced_national_conversion?(entity)
          end

          def insolvency?(entity)
            @game.first_round_insolvency?(entity)
          end

          def choice_name
            entity = current_entity
            if insolvency?(entity)
              shortfall = @game.format_currency(@game.reserved_train_price(entity) - entity.cash - entity.owner.cash)
              return "#{entity.owner.name} cannot cover #{entity.name}'s #{shortfall} shortfall for its reserved " \
                     "#{@game.reserved_train_name}"
            end

            shortfall = @game.format_currency(@depot.min_depot_price(entity) - entity.cash)
            "#{entity.owner.name} cannot cover #{entity.name}'s #{shortfall} shortfall for the cheapest train"
          end

          def choices
            return { @game.first_round_insolvency_choice => 'Declare first-round insolvency' } if insolvency?(current_entity)

            { @game.forced_national_choice => "Convert #{current_entity.name} to a national" }
          end

          def process_choose(action)
            entity = action.entity
            if action.choice == @game.first_round_insolvency_choice
              @game.declare_first_round_insolvency!(entity)
            elsif action.choice == @game.forced_national_choice
              raise GameError, "#{entity.name} cannot be converted to a national" unless forced_national?(entity)

              @game.force_national!(entity)
            else
              raise GameError, "Invalid choice: #{action.choice}"
            end
            pass!
          end

          def can_entity_buy_train?(entity)
            super && !@game.national?(entity)
          end

          def must_buy_train?(entity)
            return false if @game.national?(entity)

            entity.floated? && @game.trainless?(entity) && (!@game.fulfilled_train_obligation?(entity) || entity.type == :major)
          end

          def pass_if_cannot_buy_train?(entity)
            !must_buy_train?(entity)
          end

          def buyable_trains(entity)
            return [] if @game.national?(entity)

            obligation_active = @game.train_obligation_active?
            obligation_fulfilled = obligation_active && @game.fulfilled_train_obligation?(entity)
            return [] if obligation_fulfilled && !@game.non_starter_trains_available?

            obligation_pending = obligation_active && !obligation_fulfilled
            reserved_train_name = @game.reserved_train_name if obligation_pending
            cannot_afford_transfer = cannot_afford_transfer?(entity)
            owns_pullman = @game.pullman(entity)
            at_train_limit = at_train_limit?(entity)
            level8_available = @game.level8_train_available?

            super.reject do |train|
              pullman = @game.pullman?(train)
              owned_by_corporation = train.owned_by_corporation?

              train.rusted ||
                (pullman && (owns_pullman || (cannot_afford_transfer && owned_by_corporation))) ||
                (!pullman && at_train_limit) ||
                (owned_by_corporation && @game.national?(train.owner)) ||
                (!level8_available && train.name == '8+8') ||
                (obligation_fulfilled && @game.reserved_train?(train)) ||
                (obligation_pending && (train.name != reserved_train_name || !train.from_depot?))
            end
          end

          def log_skip(entity)
            super unless @game.national?(entity)
          end

          def cannot_afford_transfer?(entity)
            entity.cash < @game.pullman_transfer_price
          end

          def room?(entity, _shell = nil)
            super || pullman_buyable?(entity)
          end

          def pullman_buyable?(entity)
            !@game.pullman(entity) && @depot.available(entity).any? { |t| @game.pullman?(t) }
          end

          def at_train_limit?(entity)
            @game.num_corp_trains(entity) >= @game.train_limit(entity)
          end

          def spend_minmax(entity, train)
            return super if !@game.pullman?(train) || !train.owned_by_corporation?

            [@game.pullman_transfer_price] * 2
          end

          def buyable_train_variants(train, entity)
            variants = super
            return variants.select { |variant| variant[:name] == train.name } if train.owned_by_corporation?
            return variants if !train.from_depot? || !president_may_contribute?(entity)

            cheapest_names = names_of_cheapest_variants(@depot.min_depot_train)
            variants.select do |variant|
              cheapest_names.include?(variant[:name]) || variant_price(train, variant, entity) <= buying_power(entity)
            end
          end

          def variant_price(train, variant, entity)
            price = variant[:price]
            @game.abilities(entity, :train_discount, time: ability_timing) do |ability|
              next if ability.respond_to?(:count) && ability.count

              price = ability.discounted_price(train, price) if ability.trains.empty? || ability.trains.include?(variant[:name])
            end
            @game.discard_discount(train, price)
          end

          def process_buy_train(action)
            if action.train.owned_by_corporation? && action.variant && action.variant != action.train.name
              raise GameError, 'A train purchased from another railroad must keep its current type'
            end

            train = action.train
            if @game.pullman?(train) && train.owned_by_corporation? && action.price != @game.pullman_transfer_price
              price = @game.format_currency(@game.pullman_transfer_price)
              raise GameError, "A Pullman from another railroad costs exactly #{price}"
            end
            if @game.pullman?(train) && @game.pullman(action.entity)
              raise GameError, "#{action.entity.name} already owns a Pullman"
            end
            if !@game.pullman?(train) && at_train_limit?(action.entity)
              raise GameError, "#{action.entity.name} has no room for another train"
            end

            reserved = train.name == @game.reserved_train_name && train.from_depot?
            royalty = @game.pullman?(train) && train.from_depot? && !@depot.discarded.include?(train)
            @train_bought = true
            super
            @game.pay_pullman_royalty! if royalty
            @game.fulfill_train_obligation!(action.entity) if reserved
          end
        end
      end
    end
  end
end
