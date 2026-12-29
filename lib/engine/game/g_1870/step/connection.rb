# frozen_string_literal: true

module Engine
  module Game
    module G1870
      module Step
        module Connection
          def override_entities
            @round.connection_runs.keys
          end

          def active_entities
            @round.connection_runs.keys.take(1)
          end

          def current_entity
            @round.connection_runs.keys.first
          end

          def context_entities
            @round.entities
          end

          def active_context_entity
            @round.entities[@round.entity_index]
          end

          def active?
            prune_blocked_connection_runs! if @game.station_wars?
            !@round.connection_runs.empty? && !passed?
          end

          private

          def prune_blocked_connection_runs!
            loop do
              corporation, destination = @round.connection_runs.first
              break unless corporation
              break unless destination.assigned?(corporation)

              break if @game.connected_to_destination?(corporation)

              @round.connection_runs.delete(corporation)
            end
          end
        end
      end
    end
  end
end
