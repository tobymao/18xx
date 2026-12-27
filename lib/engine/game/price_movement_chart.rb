# frozen_string_literal: true

module Engine
  module Game
    module PriceMovementChart
      STANDARD_DIVIDEND_PRICE_MOVEMENTS = [
        ['Dividend 0 or withheld', '1 ←'],
        ['Dividend paid', '1 →'],
      ].freeze

      DIVIDEND_PRICE_MOVEMENTS = nil

      def price_movement_chart
        return unless dividend_price_movements
        raise NotImplementedError unless self.class::POOL_SHARE_DROP == :none

        [
          ['Action', 'Share Price Change'],
          *dividend_price_movements,
          share_sale_price_movement,
          sold_out_price_movement,
          *market_edge_price_movements,
        ]
      end

      def dividend_price_movements
        self.class::DIVIDEND_PRICE_MOVEMENTS
      end

      def share_sale_price_movement
        case sell_movement
        when :down_share
          ['Each share sold', '1 ↓']
        when :left_block
          ['One or more shares sold', '1 ←']
        else
          raise NotImplementedError
        end
      end

      def sold_out_price_movement
        ['Corporation sold out at end of SR', self.class::SOLD_OUT_INCREASE ? '1 ↑' : 'none']
      end

      def market_edge_price_movements
        return [] if @stock_market.one_d?

        [
          ['→ from the right end of a row', '1 ↑ instead'],
          ['← from the left end of a row', '1 ↓ instead'],
        ]
      end
    end
  end
end
