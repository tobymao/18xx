# frozen_string_literal: true

module Engine
  module Game
    module G18Cuba
      module Step
        module Tracker
          def abilities(entity, **kwargs, &block)
            return if @round.commissioner_used

            super
          end

          def hex_neighbors(_entity, hex)
            operator = @round.current_operator
            return if operator.type == :major && @game.hex_closed_to_majors?(hex)
            return if operator.type == :minor && !hex.tile.cities.empty? && hex != operator.tokens.first.hex

            @game.graph_for_entity(operator).connected_hexes(operator)[hex]
          end

          def process_lay_tile(action)
            if !@game.loading && !available_hex(action.entity, action.hex)
              raise GameError, "#{action.entity.name} cannot lay a tile in #{action.hex.id}"
            end

            super
            @game.after_lay_tile(action.hex, action.tile)
          end

          def potential_tiles(entity, hex)
            super.reject { |tile| @game.tile_blocked_for_corp?(tile, @round.current_operator, hex) }
          end

          def check_track_restrictions!(_entity, old_tile, new_tile)
            return if @game.loading
            return unless old_tile.cities.empty?
            return unless old_tile.towns.empty?

            old_paths = old_tile.paths
            added_paths = new_tile.paths.reject { |np| old_paths.any? { |op| np <= op } }

            if @round.current_operator.type == :major
              raise GameError, 'Standard gauge track must be extended' unless added_paths.any? { |np| np.track != :narrow }
            else
              raise GameError, 'Narrow gauge track must be extended' unless added_paths.any? { |np| np.track != :broad }
            end
          end
        end
      end
    end
  end
end
