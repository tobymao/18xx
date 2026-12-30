# frozen_string_literal: true

require_relative '../../../step/dividend'
require_relative '../../../step/half_pay'
require_relative '../../../step/minor_half_pay'

module Engine
  module Game
    module G18FL
      module Step
        class Dividend < Engine::Step::Dividend
          def share_price_change(entity, revenue = 0)
            return {} if entity.minor?
            return {} if revenue.positive? && entity.type == :five_share && entity.share_price.types.include?(:max_price)

            super
          end
        end
      end
    end
  end
end
