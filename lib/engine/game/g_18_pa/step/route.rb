# frozen_string_literal: true

require_relative '../../../step/route'

module Engine
  module Game
    module G18PA
      module Step
        class Route < Engine::Step::Route
          def process_run_routes(action)
            if !@game.loading && (action.extra_revenue || 0) != @game.extra_revenue(action.entity, action.routes)
              raise GameError, 'Incorrect Scranton mining rights bonus'
            end

            super
          end
        end
      end
    end
  end
end
