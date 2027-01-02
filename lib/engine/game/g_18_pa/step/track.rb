# frozen_string_literal: true

require_relative '../../../step/track'

module Engine
  module Game
    module G18PA
      module Step
        class Track < Engine::Step::Track
          def potential_tile_colors(entity, hex)
            colors = super
            entity.minor? ? colors & %i[yellow green] : colors
          end

          def tracker_available_hex(entity, hex)
            return if @game.ferry_build_hex?(hex) && !ferry_builder?(entity)
            return if entity.minor? && terrain_cost?(hex)

            super
          end

          def legal_tile_rotation?(entity_or_entities, hex, tile)
            entity = Array(entity_or_entities).first
            return false if @game.ferry_build_hex?(hex) && (!ferry_builder?(entity) || tile.name != '9')
            return false if entity.minor? && costly_track?(hex, tile.exits)

            super
          end

          def process_lay_tile(action)
            if @game.ferry_build_hex?(action.hex) && (!ferry_builder?(action.entity) || action.tile.name != '9')
              raise GameError, 'Only private company 5 may open the ferry by laying tile 9 in H23 before phase 5'
            end

            if action.entity.minor?
              hex = action.hex
              tile = action.tile
              unless potential_tile_colors(action.entity, hex).include?(tile.color)
                raise GameError, 'Private companies may only lay yellow track or upgrade to green when available'
              end

              exits = tile.exits.map { |edge| tile.rotate(edge, action.rotation - tile.rotation) }
              raise GameError, 'Private companies may only build track without a cost' if costly_track?(hex, exits)
            end

            super
          end

          private

          def ferry_builder?(entity)
            entity == @game.ferry_builder && !@game.phase.available?('5')
          end

          def terrain_cost?(hex)
            hex.tile.upgrades.any? { |upgrade| upgrade.cost.positive? }
          end

          def costly_track?(hex, exits)
            terrain_cost?(hex) || hex.tile.borders.any? do |border|
              neighbor = hex.neighbors[border.edge]
              border.cost&.positive? && exits.include?(border.edge) && neighbor&.targeting?(hex)
            end
          end
        end
      end
    end
  end
end
