# frozen_string_literal: true

require 'lib/settings'

module View
  module Game
    class AuctionSlots < Snabberb::Component
      include Lib::Settings

      needs :game

      def render
        props = { style: { display: 'flex', flexWrap: 'wrap', gap: '0.5rem', marginBottom: '1rem' } }
        boxes = Array.new(@game.auction_slots) { |index| render_slot(@game.auction_items[index], index + 1) }

        h('div#auction_slots', props, boxes)
      end

      def render_slot(item, slot)
        title_props = {
          style: {
            padding: '0.4rem',
            backgroundColor: color_for(:bg2),
            color: color_for(:font2),
            fontStyle: 'italic',
          },
        }
        body_props = { style: { margin: '0.3rem 0.5rem 0.4rem' } }

        h('div.card', { style: { margin: '0', minWidth: '10rem' } }, [
          h('div.title', title_props, "Auction Item #{slot}"),
          h(:div, body_props, item ? render_item(item) : [h(:div, { style: { fontStyle: 'italic' } }, 'Empty')]),
        ])
      end

      def render_item(item)
        [
          h(:div, { style: { fontWeight: 'bold' } }, item_label(item)),
          *item_details(item).map { |line| h(:div, line) },
        ]
      end

      def item_label(item)
        return item.target.sym if item.company?
        return "#{item.target.name} President's Share" if item.presidents_share?

        "#{item.target.name} #{item.share.percent}% Share"
      end

      def item_details(item)
        lines = [
          "Bid: #{@game.format_currency(item.price)}",
          "Bidder: #{item.high_bidder.name}",
        ]
        lines << "Seller: #{item.seller.name}" if item.seller
        lines
      end
    end
  end
end
