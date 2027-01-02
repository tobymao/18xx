# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18ESP
      module Step
        class CheckDestinationConnection < Engine::Step::Base
          ACTIONS = %w[destination_connection].freeze

          def actions(entity)
            return [] if entity != current_entity || entity.destination_connected?

            ACTIONS
          end

          def auto_actions(entity)
            return if @round.steps.any? { |step| step.is_a?(G18ESP::Step::Acquire) && step.acted }
            return unless @game.check_for_destination_connection?(entity)

            [Engine::Action::DestinationConnection.new(entity, corporations: [entity])]
          end

          def blocks?
            false
          end

          def process_destination_connection(action)
            corp = action.entity
            if !@game.loading && !@game.check_for_destination_connection?(corp)
              raise GameError, "#{corp.name} is not connected to its destination"
            end

            corp.goal_reached!(:destination)
            @game.clear_graph_for_entity(corp)
            track_step = @round.steps.find { |s| s.is_a?(Engine::Game::G18ESP::Step::Track) }
            track_step.reactivate_for_token!
          end
        end
      end
    end
  end
end
