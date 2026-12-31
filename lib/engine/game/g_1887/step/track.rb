# frozen_string_literal: true

require_relative '../../g_1822/step/track'

module Engine
  module Game
    module G1887
      module Step
        class Track < G1822::Step::Track
          def can_lay_tile?(entity)
            return super unless @game.industry?(entity)
            return false unless (action = get_tile_lay(entity))

            buying_power(entity) >= action[:cost] && (action[:lay] || action[:upgrade])
          end

          def check_track_restrictions!(entity, old_tile, new_tile)
            return if @game.industry_at(entity, new_tile.hex)

            super
          end

          def available_hex(entity_or_entities, hex)
            entity = Array(entity_or_entities).first
            if @game.class::INDUSTRY_HOMES.include?(hex.id)
              industry = @game.industry_at(entity, hex)
              return nil if !industry || !@game.must_upgrade_industry_home?(industry)
            elsif @game.industry?(entity) && @game.must_upgrade_industry_home?(entity)
              return nil
            end

            super
          end

          def legal_tile_rotation?(entity_or_entities, hex, tile)
            entity = Array(entity_or_entities).first
            return (hex.tile.exits - tile.exits).empty? if @game.industry_at(entity, hex)

            super
          end
        end
      end
    end
  end
end
