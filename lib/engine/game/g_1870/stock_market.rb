# frozen_string_literal: true

module Engine
  module Game
    module G1870
      class StockMarket < Engine::StockMarket
        def up(corporation, coordinates)
          r, c = coordinates
          return super if r.positive?
          return coordinates if c + 1 >= @market[r].size

          coordinates = right(corporation, coordinates)
          down(corporation, coordinates)
        end

        def right(corporation, coordinates)
          return up(corporation, coordinates) if right_ledge?(coordinates)

          super
        end

        def right_ledge?(coordinates)
          r, c = coordinates
          super || (@market.dig(r, c).type != :ignore_one_sale && @market.dig(r, c + 1)&.type == :ignore_one_sale)
        end

        def move_down_for_sale(corporation, num_shares)
          hit_soft_ledge = false
          num_shares.times do
            move_down(corporation) if hit_soft_ledge

            r, c = corporation.share_price.coordinates
            hit_soft_ledge = corporation.share_price.type != :ignore_one_sale &&
                             @market.dig(r + 1, c)&.type == :ignore_one_sale
            move_down(corporation) unless hit_soft_ledge
          end
          hit_soft_ledge
        end
      end
    end
  end
end
