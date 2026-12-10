# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'
require_relative '../../../action/bid'

module Engine
  module Game
    module G1892CT
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          PURCHASE_ACTIONS = (Engine::Step::BuySellParShares::PURCHASE_ACTIONS + [Action::Bid]).freeze

          def actions(entity)
            actions = super
            return actions if actions == ['sell_shares'] || entity != current_entity
            return actions unless can_place_any?(entity)

            actions = actions.dup
            actions.insert(actions.index('pass') || actions.size, 'bid')
            actions << 'pass' unless actions.include?('pass')
            actions
          end

          def can_buy_multiple?(entity, corporation, owner)
            super &&
              corporation.president?(entity) &&
              shares_bought_this_turn(corporation) < @game.multiple_buy_president_shares
          end

          def shares_bought_this_turn(corporation)
            @round.current_actions.sum do |action|
              action.is_a?(Action::BuyShares) && action.bundle.corporation == corporation ? action.bundle.num_shares : 0
            end
          end

          def available_cash(entity)
            @game.available_cash(entity)
          end

          def can_sell?(entity, bundle)
            super && !@game.sells_auctioned_share?(entity, bundle)
          end

          def visible_corporations
            @game.sorted_corporations.reject { |corporation| corporation.closed? || corporation == @game.bom }
          end

          def can_buy?(entity, bundle)
            bundle&.corporation&.ipoed && super
          end

          def can_dump?(entity, bundle)
            bundle.corporation == @game.bom || super
          end

          def allow_president_change?(corporation)
            corporation != @game.bom && super
          end

          def committed_cash(player, _show_hidden = false)
            @game.committed_cash(player)
          end

          def can_ipo_any?(_entity)
            false
          end

          def buyable_bank_owned_companies(_entity)
            []
          end

          def ipo_type(corporation)
            can_bid_president_share?(current_entity, corporation) ? :bid : nil
          end

          def can_place_any?(entity)
            return false if bought? || !entity.player? || !@game.auction_slot_free?

            @game.corporations.any? { |c| can_bid_president_share?(entity, c) || can_bid_share?(entity, c) } ||
              @game.buyable_bank_owned_companies.any? { |c| can_bid_company?(entity, c) }
          end

          def can_bid_company?(entity, company)
            can_place?(entity, company) && @game.auctionable_company?(company)
          end

          def can_bid_president_share?(entity, corporation)
            can_place?(entity, corporation) && @game.auctionable_presidents_share?(corporation)
          end

          def can_bid_share?(entity, corporation)
            can_place?(entity, corporation) && @game.auctionable_share?(corporation, entity)
          end

          def can_place?(entity, target)
            entity == current_entity && !bought? && @game.auction_slot_free? &&
              available_cash(entity) >= @game.min_auction_bid(target)
          end

          def bids
            {}
          end

          def min_increment
            @game.bid_multiple
          end

          def min_bid(target)
            @game.min_auction_bid(target)
          end

          def max_bid(entity, _target)
            available_cash(entity)
          end

          def bid_description
            'Initial bid for an auction slot'
          end

          def process_bid(action)
            entity = action.entity
            target = action.company || action.corporation
            raise GameError, "#{target.name} cannot be placed in an auction slot" unless placeable?(entity, target)

            min = min_bid(target)
            raise GameError, "Initial bid must be at least #{@game.format_currency(min)}" if action.price < min
            unless @game.valid_bid_amount?(action.price)
              raise GameError, "Bids must be multiples of #{@game.format_currency(@game.bid_multiple)}"
            end
            if action.price > max_bid(entity, target)
              raise GameError, "#{entity.name} cannot commit #{@game.format_currency(action.price)}"
            end

            @game.place_auction_item!(action)
            track_action(action, target)
          end

          def placeable?(entity, target)
            return can_bid_company?(entity, target) if target.company?

            can_bid_president_share?(entity, target) || can_bid_share?(entity, target)
          end
        end
      end
    end
  end
end
