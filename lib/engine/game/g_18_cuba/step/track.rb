# frozen_string_literal: true

require_relative '../../../step/tracker'
require_relative '../../../step/track'
require_relative 'rent_fc_station'
require_relative 'skip_for_national'

module Engine
  module Game
    module G18Cuba
      module Step
        class Track < Engine::Step::Track
          include RentFcStation
          include SkipForNational

          def can_rent_fc_station?(entity)
            super && can_lay_tile?(entity)
          end

          def fc_rental_useful?(entity)
            @game.fc_rental_opens_hex?(entity)
          end

          def tracker_available_hex(entity, hex)
            corp = entity.corporation? ? entity : @game.current_entity

            # 18Cuba: minors cannot build cities except on their home hex
            return nil if corp.type == :minor &&
                          !hex.tile.cities.empty? &&
                          hex != corp.tokens.first.hex

            # Majors may only lay on sugar cane hexes after the sugar_cane_open_for_majors event
            return nil if corp.type == :major &&
                          @game.sugar_cane_hex?(hex) &&
                          !@game.sugar_cane_open_for_majors?

            return nil if corp.type == :major &&
                          hex.tile.color == :white &&
                          @game.sugar_mill_hex?(hex)

            super
          end

          def process_lay_tile(action)
            if !@game.loading && !available_hex(action.entity, action.hex)
              raise GameError, "#{action.entity.name} cannot lay a tile in #{action.hex.id}"
            end

            super
            @game.after_lay_tile(action.hex, action.tile)
          end

          def potential_tiles(entity, hex)
            corp = entity.corporation? ? entity : @game.current_entity

            super.reject do |tile|
              @game.tile_blocked_for_corp?(tile, corp, hex)
            end
          end

          def check_track_restrictions!(entity, old_tile, new_tile)
            return if @game.loading || !entity.operator?

            # City tiles: "It is not necessary that any of the new track is usable by the company."
            return unless old_tile.cities.empty?

            # Sugar cane (town) tiles: "A minor company may upgrade any sugar cane field tile."
            # Majors are already blocked from pure narrow upgrades via major_tile_blocked?.
            return unless old_tile.towns.empty?

            # Gauge-appropriate track must be extended.
            old_paths = old_tile.paths
            corp = entity.corporation? ? entity : @game.current_entity
            added_paths = new_tile.paths.reject { |np| old_paths.any? { |op| np <= op } }

            if corp.type == :major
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
