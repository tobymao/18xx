# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../step/auctioner'

module Engine
  module Game
    module G1892CT
      module Step
        class AuctionBid < Engine::Step::Base
          include Engine::Step::Auctioner

          ACTIONS = %w[bid pass].freeze

          def setup
            setup_auction
            @consecutive_passes = 0
          end

          def description
            'Bid on Auction Items'
          end

          def pass_description
            'Pass (Bid)'
          end

          def active?
            !@game.auction_items.empty?
          end

          def actions(entity)
            return [] unless entity == current_entity

            ACTIONS
          end

          def available
            []
          end

          def auctioning; end

          def committed_cash(player, _show_hidden = false)
            @game.committed_cash(player)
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
            @round.next_entity_index!
          end

          def log_pass(entity)
            @log << "#{entity.name} passes"
          end

          def process_pass(action)
            log_pass(action.entity)
            @consecutive_passes += 1
            if @consecutive_passes == @round.entities.size
              @game.close_auctions!
            else
              @round.next_entity_index!
            end
          end
        end
      end
    end
  end
end
