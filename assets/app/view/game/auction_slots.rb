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
        body_props = {
          style: {
            margin: '0.3rem 0.5rem 0.4rem',
            display: 'flex',
            flexWrap: 'wrap',
            gap: '0.5rem',
          },
        }

        items = @game.auction_items.each_with_index.map { |item, index| render_item(item, index + 1) }
        items = [h(:div, { style: { fontStyle: 'italic' } }, 'No items')] if items.empty?

        h('div#auction_slots.card', { style: { marginBottom: '1rem' } }, [
          h('div.title', title_props, 'Auction'),
          h(:div, body_props, items),
        ])
      end

      def render_item(item, slot)
        props = {
          style: {
            border: "1px solid #{color_for(:font2)}",
            borderRadius: '0.3rem',
            padding: '0.3rem 0.5rem',
            minWidth: '7rem',
          },
        }

        h(:div, props, [
          h(:div, { style: { fontWeight: 'bold' } }, item_label(item)),
          *item_details(item, slot).map { |line| h(:div, line) },
        ])
      end

      def item_label(item)
        return item.target.sym if item.company?
        return "#{item.target.name} President's Share" if item.presidents_share?

        "#{item.target.name} #{item.share.percent}% Share"
      end

      def item_details(item, slot)
        lines = [
          "Slot ##{slot}",
          "Bid: #{@game.format_currency(item.price)}",
          "Bidder: #{item.high_bidder.name}",
        ]
        lines << "Seller: #{item.seller.name}" if item.seller
        lines
      end
    end
  end
end
