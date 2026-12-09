# frozen_string_literal: true

require_relative '../../../step/route'

module Engine
  module Game
    module G1892CT
      module Step
        class Route < Engine::Step::Route
          def process_run_routes(action)
            @game.check_home_station(action.routes)
            super
          end
        end
      end
    end
  end
end
