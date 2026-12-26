# frozen_string_literal: true

require_relative '../../stock_market'

module Engine
  module Game
    module G18OE
      class StockMarket < Engine::StockMarket
        def left(_corporation, coordinates)
          return coordinates if share_price(coordinates)&.price == 50

          super
        end

        def up(corporation, coordinates)
          r, c = coordinates
          return super if !r.zero? && share_price([r - 1, c])

          share_price([r, c + 1]) ? [r, c + 1] : coordinates
        end
      end
    end
  end
end
