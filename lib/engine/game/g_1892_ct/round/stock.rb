# frozen_string_literal: true

require_relative '../../../round/stock'

module Engine
  module Game
    module G1892CT
      module Round
        class Stock < Engine::Round::Stock
          def g1892ct_view
            :stock_round
          end
        end
      end
    end
  end
end
