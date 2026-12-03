# frozen_string_literal: true

require_relative '../../../step/buy_train'

module Engine
  module Game
    module G18CZ
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          def buyable_trains(entity)
            trains = super
            trains.select do |item|
              item.owner == @game.depot ||
              (train_available?(entity, item) && !@game.corporation_of_vaclav?(item.owner))
            end
          end

          def buyable_train_variants(train, entity)
            super.select do |variant|
              !@game.variant_is_rusted?(variant) &&
                train_available?(entity, variant) &&
                (runnable?(entity, variant) || can_afford?(entity, variant, train)) &&
                leaves_runnable_train?(entity, train, variant)
            end
          end

          def can_afford?(entity, variant, train)
            entity.cash >= variant[:price] || train.owner != @game.depot
          end

          def runnable?(entity, train_or_variant)
            @game.train_of_size?(train_or_variant, entity.type)
          end

          def leaves_runnable_train?(entity, train, variant)
            return true if runnable?(entity, variant)

            kept_trains = entity.trains.reject { |owned| Array(owned.rusts_on).include?(variant[:name]) }
            return true if kept_trains.any? { |owned| runnable?(entity, owned) }

            kept_trains.size + 1 < train_limit_after_buying(entity, train)
          end

          def train_limit_after_buying(entity, train)
            next_phase = @game.phase.upcoming
            phase = next_phase && Array(next_phase[:on]).include?(train.sym) ? next_phase : @game.phase.current
            phase[:train_limit][entity.type]
          end

          def can_sell?(_entity, _bundle)
            false
          end

          def pass_if_cannot_buy_train?(entity)
            !must_buy_train?(entity)
          end

          def train_available?(entity, train)
            return true if @game.train_of_size?(train, entity.type) || @game.train_of_size?(train, :small)
            return false if entity.type == :small

            return true if @game.train_of_size?(train, :medium)

            false
          end

          def check_for_cheapest_train(train); end

          def cheapest_train_price(corporation)
            cheapest_train = @depot.min_depot_train.variants.values.find do |item|
              @game.train_of_size?(item, corporation.type)
            end

            # if the discard contains a train without the variant (e.g. 2a)
            cheapest_train ||= @depot.upcoming.uniq(&:name).min_by(&:price).variants.values.find do |item|
              @game.train_of_size?(item, corporation.type)
            end

            cheapest_train[:price]
          end

          def must_take_player_loan?(corporation)
            price = cheapest_train_price(corporation)
            (@game.buying_power(corporation) + corporation.owner.cash) < price
          end
        end
      end
    end
  end
end
