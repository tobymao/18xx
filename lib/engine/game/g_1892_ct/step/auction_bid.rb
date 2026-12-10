# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'
require_relative '../../../step/auctioner'

module Engine
  module Game
    module G1892CT
      module Step
        class AuctionBid < Engine::Step::BuySellParShares
          include Engine::Step::Auctioner

          def setup
            super
            setup_auction
            @consecutive_passes ||= 0
          end

          def description
            'Sell Shares, then Bid on Auction Items'
          end

          def pass_description
            'Pass (Bid)'
          end

          def active?
            !@game.auction_items.empty?
          end

          def actions(entity)
            return [] unless entity == current_entity

            actions = %w[bid]
            actions << 'sell_shares' if can_sell_any?(entity)
            actions << 'pass'
            actions
          end

          def auto_actions(_entity); end

          def available
            []
          end

          def auctioning; end

          def committed_cash(player, _show_hidden = false)
            @game.committed_cash(player)
          end

          def can_sell?(entity, bundle)
            super && !@game.sells_auctioned_share?(entity, bundle)
          end

          def track_action(action, corporation, player_action = true)
            @round.current_actions << action if player_action
            @round.players_history[action.entity.player][corporation] << action
          end

          def min_increment
            @game.bid_multiple
          end

          def min_bid(target)
            @game.auction_item_for(target).price + @game.bid_multiple
          end

          def max_bid(player, _target)
            (@game.available_cash(player).to_f / @game.bid_multiple).floor * @game.bid_multiple
          end

          def can_bid_item?(player, item)
            item.high_bidder != player && item.seller != player && min_bid(item.target) <= max_bid(player, item.target)
          end

          def process_bid(action)
            entity = action.entity
            target = action.company || action.corporation
            item = @game.auction_item_for(target)
            raise GameError, "#{target.name} is not in an auction slot" unless item
            raise GameError, "#{entity.name} already has the high bid on #{item.name}" if item.high_bidder == entity
            raise GameError, "#{entity.name} cannot bid on their own share" if item.seller == entity

            min = min_bid(target)
            raise GameError, "Bid must be at least #{@game.format_currency(min)}" if action.price < min
            unless @game.valid_bid_amount?(action.price)
              raise GameError, "Bids must be multiples of #{@game.format_currency(@game.bid_multiple)}"
            end
            if action.price > max_bid(entity, target)
              raise GameError, "#{entity.name} cannot commit #{@game.format_currency(action.price)}"
            end

            @game.overbid_auction_item!(item, action)
            @consecutive_passes = 0
            end_turn!
          end

          def log_pass(entity)
            @log << "#{entity.name} passes"
          end

          def process_pass(action)
            log_pass(action.entity)
            @consecutive_passes = @round.current_actions.empty? ? @consecutive_passes + 1 : 0
            if @consecutive_passes == @round.entities.size
              @game.close_auctions!
            else
              end_turn!
            end
          end

          def end_turn!
            @round.next_entity_index!
            setup
          end
        end
      end
    end
  end
end
