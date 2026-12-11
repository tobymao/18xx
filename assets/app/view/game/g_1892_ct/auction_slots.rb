# frozen_string_literal: true

require 'lib/settings'
require 'view/game/actionable'

module View
  module Game
    module G1892CT
      class AuctionSlots < Snabberb::Component
        include Actionable
        include Lib::Settings

        needs :step, default: nil

        def render
          props = { style: { display: 'flex', flexWrap: 'wrap', gap: '0.5rem', margin: '1rem 0' } }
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
            render_bid_input(item),
          ].compact
        end

        def render_bid_input(item)
          bidder = @step&.current_entity
          return if !bidder || !@step.can_bid_item?(bidder, item)

          input = h(:input, style: { width: '4rem', marginRight: '0.3rem' }, props: {
                      value: @step.min_bid(item.target),
                      step: @step.min_increment,
                      min: @step.min_bid(item.target),
                      max: @step.max_bid(bidder, item.target),
                      type: 'number',
                    })
          bid = -> { create_bid(bidder, item, input) }

          h(:div, { style: { marginTop: '0.3rem' } }, [input, h(:button, { on: { click: bid } }, 'Bid')])
        end

        def create_bid(bidder, item, input)
          price = input.JS['elm'].JS['value'].to_i
          target = item.company? ? { company: item.target } : { corporation: item.target }
          process_action(Engine::Action::Bid.new(bidder, price: price, **target))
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
end
