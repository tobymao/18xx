# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18ESP
      module Step
        class CheckDestinationConnection < Engine::Step::Base
          ACTIONS = %w[destination_connection].freeze

          def actions(entity)
            return [] if entity != current_entity || !entity.corporation? || entity.destination_connected?

            ACTIONS
          end

          def description
            'Check destination connection'
          end

          def blocks?
            false
          end

          def process_destination_connection(action)
            corp = action.corporations.first
            corp.goal_reached!(:destination)
            @game.clear_graph_for_entity(corp)
            # Track may have been skipped by skip_steps because can_token? was
            # false while the token was still blocked.  Now that goal_reached!
            # released it, reactivate Track so place_token remains available.
            track_step = @round.steps.find { |s| s.is_a?(Engine::Game::G18ESP::Step::Track) }
            track_step&.reactivate_for_token!
            @passed = true
          end
        end
      end
    end
  end
end
