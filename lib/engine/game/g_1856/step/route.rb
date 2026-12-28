# frozen_string_literal: true

require_relative '../../../step/route'

module Engine
  module Game
    module G1856
      module Step
        class Route < Engine::Step::Route
          def skip!
            super
            @round.route_skipped[current_entity] = true
            @round.pay_interest!(current_entity)
          end
        end
      end
    end
  end
end
