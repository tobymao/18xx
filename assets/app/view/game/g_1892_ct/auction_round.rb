# frozen_string_literal: true

require 'view/game/corporation'
require 'view/game/g_1892_ct/auction_slots'
require 'view/game/round/auction'
require 'view/game/sell_shares'

module View
  module Game
    module G1892CT
      class AuctionRound < View::Game::Round::Auction
        needs :user, default: nil, store: true

        def render_turn_bid
          return super unless @step.respond_to?(:can_bid_item?)

          h(:div, [h(AuctionSlots, step: @step), *render_sell_corporations, super].compact)
        end

        def render_sell_corporations
          return [] unless @current_entity&.player?

          props = { style: { display: 'inline-block', verticalAlign: 'top' } }
          @game.corporations.select { |c| c.ipoed && !@current_entity.shares_of(c).empty? }.map do |corporation|
            h(:div, props, [
              h(Corporation, corporation: corporation),
              h(SellShares, player: @current_entity, corporation: corporation),
            ])
          end
        end
      end
    end
  end
end
