# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'
require_relative '../../../action/buy_corporation'
require_relative '../../../action/convert'
require_relative '../../../action/choose'
require_relative '../../../action/merge'
require_relative 'skip_auto_action'

module Engine
  module Game
    module G18OE
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          include SkipAutoAction

          PURCHASE_ACTIONS = Engine::Step::BuySellParShares::PURCHASE_ACTIONS +
                             [Action::Choose, Action::BuyCorporation, Action::Merge]

          def round_state
            super.merge(merge_target: nil, merge_initiator: nil, merged_majors: [], pending_bbbt_action: nil,
                        protected_corporation: nil)
          end

          def setup
            super

            @converting = nil
            @converted = nil

            @sold = false
            @private_action_used = false
            @round.pending_bbbt_action = nil
            @sale_prices = {}
          end

          def actions(entity)
            return corporation_actions(entity) if entity.corporation?
            return [] unless entity == current_entity
            return must_sell_actions(entity) if must_sell?(entity) || must_reduce_privates?(entity)
            return converting_actions(entity) if @converting
            return converted_actions(entity) if @converted

            actions = []
            actions << 'buy_shares' if can_buy_any?(entity)
            actions << 'par' if can_ipo_any?(entity) || can_float_minor?(entity)
            actions << 'buy_company' if !purchasable_companies(entity).empty? || !buyable_bank_owned_companies(entity).empty?
            actions << 'buy_corporation' if can_buy_any_corporation?(entity)
            actions << 'sell_shares' if can_sell_any?(entity)
            actions << 'choose' if choose_available?(entity)
            actions << 'pass' if !can_float_minor?(entity) && (!actions.empty? || can_convert_any?(entity))
            actions << 'skip' if (actions.empty? || @game.loading) && needs_skip_action?(entity)
            actions
          end

          def purchasable_companies(player)
            return [] unless can_trade?(player)

            @game.purchasable_companies(player).reject { |company| @game.face_down_private?(company) }
          end

          def can_trade?(player)
            @game.turn == 1 && @round.current_actions.empty? &&
              @game.num_certs(player) < @game.cert_limit(player)
          end

          def can_buy_any_corporation?(player)
            return false unless can_trade?(player)

            merged = @game.merged_minors.values.flatten
            @game.corporations.any? { |corporation| tradable_minor?(player, corporation, merged) }
          end

          def can_buy_corporation?(player, corporation)
            can_trade?(player) && tradable_minor?(player, corporation, @game.merged_minors.values.flatten)
          end

          def price_range(player, _target)
            [0, player.cash]
          end

          def validate_trade_price!(price, range)
            min, max = range
            return if price.is_a?(Integer) && price >= min && price <= max

            raise GameError, "Price must be a whole amount from #{@game.format_currency(min)} " \
                             "to #{@game.format_currency(max)}"
          end

          def process_buy_company(action)
            company = action.company
            seller = company.owner
            player = action.entity

            if seller == @game.bank
              raise GameError, "Cannot buy #{company.name}" unless buyable_bank_owned_companies(player).include?(company)
              if action.price != company.value
                raise GameError, "#{company.name} must be bought for #{@game.format_currency(company.value)}"
              end

              return super
            end

            raise GameError, "Cannot buy #{company.name}" unless purchasable_companies(player).include?(company)

            price = action.price
            validate_trade_price!(price, price_range(player, company))

            company.owner = player
            seller.companies.delete(company)
            player.companies << company
            player.spend(price, seller) if price.positive?
            track_action(action, company)
            @log << "#{player.name} buys #{company.name} from #{seller.name} for #{@game.format_currency(price)}"
            @game.after_buy_company(player, company, price)
            pass!
          end

          def process_buy_corporation(action)
            player = action.entity
            corporation = action.corporation
            raise GameError, "Cannot buy #{corporation&.name || 'that corporation'}" unless
              can_buy_corporation?(player, corporation)

            price = action.price
            validate_trade_price!(price, price_range(player, corporation))

            seller = corporation.owner
            @log << "#{player.name} buys #{corporation.name} from #{seller.name} for #{@game.format_currency(price)}"
            @game.share_pool.transfer_shares(
              corporation.presidents_share.to_bundle, player,
              spender: player, receiver: seller, price: price
            )
            track_action(action, corporation)
            pass!
          end

          def tradable_minor?(player, corporation, merged)
            return false unless corporation&.corporation?
            return false if corporation.type != :minor || corporation.closed? || !corporation.floated?
            return false if merged.include?(corporation)

            seller = corporation.owner
            return false unless seller&.player?

            seller != player && corporation.presidents_share&.owner == seller
          end

          def must_sell_actions(entity)
            actions = []
            actions << 'sell_shares' if can_sell_any?(entity)
            actions << 'choose' if can_act_on_any_private?(entity)
            actions
          end

          def must_reduce_privates?(entity)
            over_certificate_limit?(entity) && entity.companies.any? do |company|
              !@game.face_down_private?(company) && can_act_on_private?(entity, company)
            end
          end

          def choose_available?(entity)
            return can_act_on_any_private?(entity) unless non_private_choices_allowed?(entity)

            can_merge_any?(entity) || can_remove_any_corporation?(entity) || can_reserve_any?(entity) ||
              can_act_on_any_private?(entity)
          end

          def can_act_on_any_private?(player)
            player.companies.any? { |company| can_act_on_private?(player, company) }
          end

          def can_act_on_private?(player, company)
            return false if @game.face_down_private?(company) && !@game.bbbt_choices(player, company)

            @game.private_company?(company) && company.owner == player && player == current_entity &&
              (!@private_action_used || over_certificate_limit?(player)) && @round.current_actions.empty?
          end

          def needs_skip_action?(player)
            return false unless @round.current_actions.empty?

            majors = @game.corporations.select do |c|
              %i[major national].include?(c.type) && c.floated? && !@game.merge_share(c)
            end
            minors = @game.corporations.select { |c| c.type == :minor && c.floated? && c.owner&.player? }
            return false if majors.empty? || minors.empty?

            majors.any? { |major| major.president?(player) } || minors.any? { |minor| minor.owner == player }
          end

          def can_merge_any?(player)
            @game.corporations.any? { |corporation| can_merge?(player, corporation) }
          end

          def over_certificate_limit?(player)
            @game.num_certs(player) > @game.cert_limit(player)
          end

          def non_private_choices_allowed?(player)
            !over_certificate_limit?(player)
          end

          def can_merge?(player, corporation)
            @round.current_actions.empty? && !@game.merge_minors(player, corporation).empty?
          end

          def can_remove_any_corporation?(player)
            @game.corporations.any? { |corporation| can_remove_corporation?(player, corporation) }
          end

          def can_remove_corporation?(_player, corporation)
            @round.current_actions.empty? && @game.removable_regional?(corporation)
          end

          def can_reserve_any?(player)
            @game.corporations.any? { |corporation| can_reserve?(player, corporation) }
          end

          def can_reserve?(player, corporation)
            @game.can_reserve_regional?(player, corporation)
          end

          def pass_description
            return super if @round.current_actions.empty?
            return super unless actions(current_entity) == %w[choose pass]

            'Pass (Reserve Share)'
          end

          def choice_available?(entity)
            (entity.corporation? || entity.company?) && !entity_choices(entity).empty?
          end

          def choice_companies(player)
            return [] unless player.player?

            @game.companies_sort(player.companies).select { |company| choice_available?(company) }
          end

          def choice_name
            nil
          end

          def entity_choices(target)
            return private_choices(target) if target.company?
            return {} unless non_private_choices_allowed?(current_entity)

            corporation = target
            choices = {}
            choices['remove'] = 'Remove from game' if can_remove_corporation?(current_entity, corporation)
            choices['reserve'] = 'Reserve share' if can_reserve?(current_entity, corporation)
            choices
          end

          def private_choices(company)
            return {} unless can_act_on_private?(current_entity, company)

            remove_blocked = (company == @game.bbbt_private && @game.custodial_share_active?) ||
                             (company == @game.brandt_private && !@game.brandt_hexes.empty?)
            choices = {}
            unless @game.face_down_private?(company)
              choices['remove_private'] = 'Remove from game' unless remove_blocked
              choices['flip_private'] = 'Flip face down'
            end
            if company == @game.bbbt_private && (ability_choices = @game.bbbt_choices(current_entity, company))
              choices.merge!(ability_choices)
            end
            choices
          end

          def process_choose(action)
            return process_private_choice(action) if action.target&.company?
            raise GameError, "Cannot choose #{action.choice} while above the certificate limit" unless
              non_private_choices_allowed?(action.entity)

            return remove_regional(action) if action.target && action.choice == 'remove'
            return reserve_regional(action) if action.target && action.choice == 'reserve'

            major = @game.corporation_by_id(action.choice)
            raise GameError, "Cannot merge into #{action.choice}" if !major || !can_merge?(action.entity, major)

            @round.merge_target = major
            @round.merge_initiator = action.entity
          end

          def process_private_choice(action)
            player = action.entity
            company = action.target
            raise GameError, "Cannot #{action.choice} #{company.name}" unless private_choices(company).key?(action.choice)

            return start_bbbt(action) if bbbt_ability_choice?(action.choice)

            if action.choice == 'flip_private'
              @log << "#{player.name} turns #{company.name} face down"
              @game.flip_private!(company)
              @log << "#{company.name} is removed from the game" if company.closed?
            else
              @log << "#{player.name} removes #{company.name} from the game"
              @game.remove_private!(company)
            end
            @private_action_used = true
          end

          def bbbt_ability_choice?(choice)
            %w[bbbt_repar bbbt_custody bbbt_protect].include?(choice)
          end

          def start_bbbt(action)
            mode = { 'bbbt_repar' => :repar, 'bbbt_custody' => :custody, 'bbbt_protect' => :protect }[action.choice]
            bbbt_step.start!(action.entity, mode)
          end

          def bbbt_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::BBBTAbility) }
          end

          def use_private_action!
            @private_action_used = true
          end

          def remove_regional(action)
            regional = action.target
            raise GameError, "Cannot remove #{regional.id}" unless can_remove_corporation?(action.entity, regional)

            @log << "#{action.entity.name} removes #{regional.name} from the game"
            @game.remove_regional!(regional)
            track_action(action, regional)
          end

          def reserve_regional(action)
            regional = action.target
            player = action.entity
            raise GameError, "Cannot reserve #{regional.name}" unless can_reserve?(player, regional)

            @log << "#{player.name} reserves a share of #{regional.name}"
            @game.reserve_share!(regional)
          end

          def reservation_prompt?(action)
            return false unless @game.reserved_shares?
            return false if @game.turn != 1 || @converting || @round.pending_share_buy

            bundle = action.bundle
            corporation = bundle.corporation
            return false if corporation.type != :regional || bundle.presidents_share
            return false if bundle.owner != corporation.ipo_owner || corporation.owner == action.entity

            @game.can_reserve_regional?(corporation.owner, corporation)
          end

          def can_buy_reserved_share?(entity, bundle)
            return false unless @game.reserved_share_buyable?(entity, bundle)

            corporation = bundle.corporation
            available_cash(entity) >= modify_purchase_price(bundle) &&
              !@round.players_sold[entity][corporation] &&
              (can_buy_multiple?(entity, corporation, bundle.owner) || !bought?) &&
              can_gain?(entity, bundle)
          end

          def process_buy_shares(action, held: false)
            return buy_back_insolvent!(action) if insolvent_pool_bundle?(action.bundle)

            if !held && reservation_prompt?(action)
              check_legal_buy(action.entity, action.bundle, swap: action.swap)
              @round.pending_share_buy = action
            elsif !held && custodianship_prompt?(action)
              check_legal_buy(action.entity, action.bundle, swap: action.swap)
              @round.pending_bbbt_action = action
            else
              super(action)
            end
          end

          def custodianship_prompt?(action)
            return false unless @game.bbbt_available?
            return false if @round.pending_bbbt_action
            return false if @converting || @converted

            buyer = action.entity
            return false if buyer == @game.bbbt_owner

            bundle = action.bundle
            return false unless bundle
            return false unless bundle.owner.corporation?

            corporation = bundle.corporation
            owner = @game.bbbt_owner
            return false unless owner
            return false unless corporation.president?(owner)
            return false if @game.custodial_share(corporation)
            return false unless @game.custodial_share_for(corporation)
            return false if corporation.type == :major && !takes_last_treasury_share?(corporation, bundle)

            true
          end

          def takes_last_treasury_share?(corporation, bundle)
            corporation.treasury_shares.reject(&:president).all? { |share| bundle.shares.include?(share) }
          end

          def protection_prompt?(action)
            return false unless @game.bbbt_available?
            return false if @round.pending_bbbt_action
            return false if @converting

            seller = action.entity
            return false if seller == @game.bbbt_owner

            corporation = action.bundle.corporation

            @game.protectable?(corporation)
          end

          def buy_back_insolvent!(action)
            player = action.entity
            bundle = action.bundle
            corporation = bundle.corporation
            check_legal_buy(player, bundle)

            @round.players_bought[player][corporation] += bundle.percent
            @game.share_pool.transfer_shares(
              bundle, player,
              spender: player, receiver: @game.bank, price: @game.insolvent_purchase_price(corporation)
            )
            @game.restore_insolvent!(corporation)
            track_action(action, corporation)
          end

          def corporation_actions(corporation)
            return [] unless can_convert?(corporation, current_entity)

            %w[convert pass]
          end

          def can_buy_any_from_ipo?(entity)
            return true if can_buy_custodial_share?(entity)
            return super if @game.major_phase?

            @game.corporations.any? do |corporation|
              @game.parred_regional?(corporation) && can_buy?(entity, corporation.presidents_share.to_bundle)
            end
          end

          def can_buy_custodial_share?(entity)
            return false if entity != @game.bbbt_owner
            return false unless (share = @game.active_custodial_share)

            can_buy?(entity, share.to_bundle)
          end

          def can_buy?(entity, bundle)
            return false if bundle && @game.insolvent?(bundle.corporation) && !insolvent_pool_bundle?(bundle)
            return false if treasury_share_off_sale?(bundle)

            # During conversion lock-in: only the new major's IPO is available.
            return false if @converted && bundle.corporation != @converted

            # During pre-conversion window: restrict to the converting regional only.
            # §9.3 step 1: president-only, one share max from the converting corp.
            if @converting
              return false if bundle.corporation != @converting
              return false unless bundle.corporation.president?(entity)
              return false if bought_corporation == bundle.corporation
            end
            return can_buy_reserved_share?(entity, bundle) if bundle && !bundle.buyable

            super
          end

          def can_gain?(entity, bundle, exchange: false)
            # §10.2: president buying own pool shares is allowed above the holding cap.
            # Bypass holding_ok?; all other checks (bought?, cash, cert limit) run via super.
            if bundle&.owner&.share_pool? && bundle.corporation.president?(entity)
              return !bundle.corporation.counts_for_limit || exchange || @game.num_certs(entity) < @game.cert_limit(entity)
            end

            super
          end

          def modify_purchase_price(bundle)
            return @game.insolvent_purchase_price(bundle.corporation) if insolvent_pool_bundle?(bundle)
            return bundle.corporation.share_price.price * 2 if president_pool_overcap_buy?(current_entity, bundle)

            super
          end

          def can_sell?(entity, bundle)
            return false unless bundle
            return false if %i[regional minor].include?(bundle.corporation.type)
            return false if @converting || bundle.corporation == @converted

            super
          end

          def can_float_minor?(entity)
            return false unless entity.player?

            !bought? && entity.companies.any? { |company| @game.company_becomes_minor?(company) }
          end

          def can_convert_any?(player)
            return false if @converting

            @game.corporations.any? { |corp| can_convert?(corp, player) }
          end

          def can_convert?(corporation, player)
            return false if @converting
            return false unless @game.major_phase?
            return false unless corporation.type == :regional
            return false if @sold
            return false if @converted
            # Conversion is its own action: no conversion after a normal share purchase.
            return false if bought?

            # Any player owning ≥50% (president's share, or both 25% non-president
            # shares) may trigger conversion.
            return true if corporation.president?(player)

            corporation.share_holders[player] >= 50 && can_buy_major_share?(corporation, player)
          end

          def can_buy_major_share?(corporation, player)
            sale_value = player.shares_by_corporation.sum do |corp, _|
              sellable_bundles(player, corp).max_by(&:price)&.price || 0
            end
            return false if sale_value.zero? && @game.num_certs(player) >= @game.cert_limit(player)

            player.cash + sale_value >= major_par_price(corporation).price
          end

          def major_par_price(corporation)
            @game.stock_market.find_relative_share_price(corporation.par_price, corporation, %i[right right up])
          end

          def float_major(corporation)
            # Step 1: Resize existing shares (50% president → 20%, 25% others → 10%)
            @game.shares_for_corporation(corporation).each do |share|
              share.percent = share.president ? 20 : 10
            end

            # Step 2: Recompute share_holders percentages from the resized shares
            corporation.share_holders.each_key do |sh|
              corporation.share_holders[sh] = sh.shares_by_corporation[corporation].sum(&:percent)
            end

            # Step 3: Locate the major par cell (right×2, up×1 from the regional's current par)
            target_price = major_par_price(corporation)

            # Step 4: Move stock market token to major par cell and update par_price.
            # Directly calling move() avoids relying on three incremental moves from
            # the current position (which can drift if price was ever touched).
            @game.stock_market.move(corporation, target_price.coordinates)
            corporation.par_price = target_price

            # Step 5: Promote to major (do this after price moves so move logic
            # doesn't see a half-converted corporation)
            corporation.type = :major
            @game.place_major_par_marker!(corporation)

            # Step 6: Issue the 6 new 10% IPO shares.
            # add_new_share registers each share in @_shares immediately, keeping
            # the share cache consistent for all subsequent can_buy? checks.
            @game.class::CONVERSION_NEW_SHARES.times do |index|
              share = Share.new(corporation, owner: corporation.ipo_owner, percent: 10, index: 4 + index)
              @game.add_new_share(share)
            end

            corporation.tokens.concat([40, 60, 60, 80, 80, 80].map { |price| Engine::Token.new(corporation, price: price) })
            @game.minor_regional_order -= [corporation]
          end

          def help
            conversion_message = conversion_help_message
            return conversion_message if conversion_message

            data = track_rights_help_data
            return super unless data

            lines = []
            lines << data[:intro] if data[:intro]
            lines << 'Available track rights zones'
            if data[:zones].empty?
              lines << 'No track rights zones left.'
            else
              data[:zones].each do |zone|
                lines << "#{zone[:name]} (#{zone[:code]}): #{zone[:chits]} #{zone[:chits] == 1 ? 'chit' : 'chits'} left"
              end
            end
            lines << "Removed regionals: #{data[:removed_regionals].join(', ')}." unless data[:removed_regionals].empty?
            lines
          end

          def help_view
            'G18OE::ZoneHelp' if track_rights_help_data
          end

          def track_rights_help_data
            return if conversion_help_message

            show_track_rights = can_float_minor?(current_entity) || first_stock_round?
            return unless show_track_rights

            {
              intro: help_intro,
              zones: @game.minor_available_regions.select { |_, chits| chits.positive? }.map do |zone, chits|
                { code: zone, name: @game.track_rights_zone_name(zone), chits: chits }
              end,
              removed_regionals: first_stock_round? ? @game.removed_regionals.map(&:full_name) : [],
            }
          end

          def help_intro
            nil
          end

          def float_minor(action)
            corporation = action.corporation
            entity = action.entity
            company = find_minor_company(corporation)
            raise GameError, "#{entity.name} does not own #{company.name}" unless company.owner == entity

            @log << "#{entity.name} floats #{company.sym}"

            share = corporation.ipo_shares.first
            @round.players_bought[entity][corporation] += share.percent
            buy_shares(entity, share.to_bundle, exchange: company, silent: true)
            if company == @game.minor_d_private
              entity.companies.delete(company)
              company.owner = corporation
              corporation.companies << company
            else
              @game.remove_private!(company)
            end
            track_action(action, action.corporation)
          end

          def find_minor_company(minor)
            @game.companies.find { |c| c.id == minor.id }
          end

          def ipo_type(entity)
            if entity.type == :minor && current_entity.companies.include?(find_minor_company(entity))
              :form
            elsif entity.type == :minor
              'Must have bought minor in auction phase'
            else
              :par
            end
          end

          def visible_corporations
            minors, others = @game.sorted_corporations.partition { |corporation| corporation.type == :minor }
            others + minors
          end

          def sellable_bundles(player, corporation)
            bundles = @game.bundles_for_corporation(player, corporation).select { |bundle| can_sell?(player, bundle) }
            return bundles if bundles.empty?

            price = sale_price(corporation)
            bundles.each { |bundle| bundle.share_price = price }
          end

          def process_sell_shares(action, held: false)
            if !held && protection_prompt?(action)
              raise GameError, "Cannot sell shares of #{action.bundle.corporation.name}" unless
                can_sell?(action.entity, action.bundle)

              @round.pending_bbbt_action = action
              return
            end

            price = sale_price(action.bundle.corporation)
            action.bundle.share_price = price
            super(action)
            @sale_prices[action.bundle.corporation] = price
            @sold = true
          end

          def process_convert(action)
            @converting = action.entity
            track_action(action, action.entity)
            @log << "#{current_entity.name} triggers conversion of #{action.entity.name}"
          end

          def process_par(action)
            if action.corporation.type == :minor
              float_minor(action)
            else
              super
            end

            @game.minor_regional_order << action.corporation

            close_unfloated_regionals_at_maximum!
          end

          def close_unfloated_regionals_at_maximum!
            return unless @game.regionals_in_play >= @game.max_floated_regionals

            leftovers = @game.corporations.reject { |corp| corp.ipoed || corp.type == :minor }
            return if leftovers.empty?

            leftovers.each { |corp| @game.remove_regional!(corp, stock_action: false) }

            pass!
          end

          def get_par_prices(entity, corp)
            prices = @game.stock_market.par_prices
            case corp.type
            when :minor
              prices
            when :regional
              affordable_regional_par_prices(entity)
            else
              super
            end
          end

          def affordable_regional_par_prices(entity)
            @game.stock_market.par_prices.select { |price| price.price * 2 <= available_cash(entity) }
          end

          def check_legal_buy(entity, shares, exchange: nil, swap: nil, allow_president_change: true)
            raise GameError, "Cannot buy a share of #{shares&.corporation&.name}" if
              !can_buy?(entity, shares.to_bundle) && !swap && !exchange
          end

          def pass!
            if @converting
              complete_conversion
              return
            end

            @converted = nil

            super
          end

          def log_pass(entity)
            return if bought?

            @log << "#{entity.name} passes"
          end

          private

          def sale_price(corporation)
            @sale_prices[corporation] || corporation.share_price&.price
          end

          def converting_actions(entity)
            actions = []
            actions << 'buy_shares' if can_buy_conversion_share?(entity, @converting)
            actions << 'pass'
            actions
          end

          def converted_actions(entity)
            actions = []
            actions << 'sell_shares' if can_sell_any?(entity)
            actions << 'buy_shares' if !bought? && can_buy_conversion_share?(entity, @converted)
            actions << 'pass' if !actions.empty? && @converted.president?(entity)
            actions
          end

          def can_buy_conversion_share?(entity, corporation)
            corporation.ipo_shares.any? { |share| can_buy?(entity, share.to_bundle) }
          end

          def conversion_help_message
            return unless @converted
            return if @converted.president?(current_entity)

            "#{current_entity.name} must purchase one share of #{@converted.name} to become president."
          end

          def first_stock_round?
            @game.turn == 1 && @round.instance_of?(Engine::Round::Stock)
          end

          def bought_corporation
            @round.current_actions.find { |x| x.is_a?(Action::BuyShares) }&.bundle&.corporation
          end

          def treasury_share_off_sale?(bundle)
            return false if @game.major_phase? || !bundle

            corporation = bundle.corporation
            return false if bundle.owner != corporation.ipo_owner || !corporation.ipoed

            !(@game.parred_regional?(corporation) && bundle.presidents_share && bundle.percent == corporation.presidents_percent)
          end

          def insolvent_pool_bundle?(bundle)
            return false unless bundle&.owner&.share_pool?
            return false unless bundle.presidents_share

            @game.insolvent?(bundle.corporation)
          end

          def president_pool_overcap_buy?(entity, bundle)
            return false unless bundle&.owner&.share_pool?

            corp = bundle.corporation
            return false unless %i[major national].include?(corp.type)
            return false unless corp.president?(entity)

            entity.common_percent_of(corp) >= @game.major_max_ownership_percent
          end

          def complete_conversion
            corporation = @converting
            float_major(corporation)
            @converted = corporation
            @converting = nil
            @log << "#{corporation.name} converts from regional to major"
          end
        end
      end
    end
  end
end
