# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18ESP
      module Step
        class CheckDestinationConnection < Engine::Step::Base
          ACTIONS = %w[destination_connection].freeze

          def actions(entity)
            return [] unless @round.check_destination
            return [] unless entity == current_entity
            return [] if !entity.corporation? || !entity.destination || entity.destination_connected?

            ACTIONS
          end

          def auto_actions(entity)
            corporations = @game.check_for_destination_connection?(entity) ? [entity] : []

            [Engine::Action::DestinationConnection.new(entity, corporations: corporations)]
          end

          def description
            'Check destination connection'
          end

          def round_state
            { check_destination: true }
          end

          def setup
            @round.check_destination = true
          end

          def skip!; end

          def process_destination_connection(action)
            action.corporations.each do |corporation|
              corporation.goal_reached!(:destination)
              @game.clear_graph_for_entity(corporation)
            end
            @round.check_destination = false
          end
        end
      end
    end
  end
end
