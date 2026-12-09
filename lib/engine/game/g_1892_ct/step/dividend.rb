# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G1892CT
      module Step
        class Dividend < Engine::Step::Dividend
          def share_price_change(entity, revenue)
            return { share_direction: :left, share_times: 1 } unless revenue.positive?

            price = entity.share_price.price
            return {} if revenue < price

            { share_direction: :right, share_times: revenue < price * 2 ? 1 : 2 }
          end
        end
      end
    end
  end
end
