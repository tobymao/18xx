# frozen_string_literal: true

require 'lib/settings'

module View
  module Game
    class AuctionSlots < Snabberb::Component
      include Lib::Settings

      needs :game

      def render
        title_props = {
          style: {
            padding: '0.4rem',
            backgroundColor: color_for(:bg2),
            color: color_for(:font2),
            fontStyle: 'italic',
          },
        }
        body_props = { style: { margin: '0.3rem 0.5rem 0.4rem' } }

        items = @game.auction_items.map do |item|
          h(:div, "#{item.name}: #{@game.format_currency(item.price)} (#{item.high_bidder.name})")
        end
        items = [h(:div, { style: { fontStyle: 'italic' } }, 'No items')] if items.empty?

        h('div#auction_slots.card', { style: { marginBottom: '1rem' } }, [
          h('div.title', title_props, 'Auction'),
          h(:div, body_props, items),
        ])
      end
    end
  end
end
