# frozen_string_literal: true

module Engine
  module Game
    module PriceMovementChart
      SOLD_OUT_LABEL = 'Corporation sold out at end of SR'

      def price_movement_chart
        raise NotImplementedError unless self.class::POOL_SHARE_DROP == :none

        [
          ['Action', 'Share Price Change'],
          *dividend_price_movements,
          share_sale_price_movement,
          sold_out_price_movement,
          *other_price_movements,
          *top_row_price_movements,
          *market_edge_price_movements,
        ]
      end

      def dividend_price_movements
        [['Dividend 0 or withheld', '1 ←'], *paid_dividend_price_movements]
      end

      def paid_dividend_price_movements
        return [['Dividend paid', '1 →']] unless dividend_price_multiples

        prices = dividend_price_multiples.map { |multiple| multiple == 1 ? 'share price' : "#{multiple}x share price" }
        [
          ["Dividend < #{prices.first}", 'none'],
          *prices.map.with_index(1) { |price, times| ["Dividend ≥ #{price}", "#{times} →"] },
        ]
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
        [sold_out_label, self.class::SOLD_OUT_INCREASE ? '1 ↑' : 'none']
      end

      def sold_out_label
        self.class::SOLD_OUT_LABEL
      end

      def other_price_movements
        []
      end

      def top_row_price_movements
        case self.class::SOLD_OUT_TOP_ROW_MOVEMENT
        when :none
          []
        when :down_right
          [['↑ from the top row', '1 ↓ and 1 → instead']]
        else
          raise NotImplementedError
        end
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
