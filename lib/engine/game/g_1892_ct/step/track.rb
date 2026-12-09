# frozen_string_literal: true

require_relative '../../../step/track'

module Engine
  module Game
    module G1892CT
      module Step
        class Track < Engine::Step::Track
          def available_hex(entity_or_entities, hex)
            return unless adjacent_to_first_build?(hex)

            super
          end

          def process_lay_tile(action)
            raise GameError, 'Second build must be on or adjacent to the first' unless adjacent_to_first_build?(action.hex)

            super
          end

          def adjacent_to_first_build?(hex)
            first = @round.laid_hexes.first
            !first || first == hex || first.all_neighbors.value?(hex)
          end
        end
      end
    end
  end
end
