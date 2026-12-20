# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module Step
        module TrackRightsTokener
          def track_rights_available_hex(entity, hex)
            return nil unless @game.city_in_track_rights?(entity, hex)

            tokener_available_hex(entity, hex)
          end

          def check_connected(entity, city, hex)
            city_string = hex.tile.cities.size > 1 ? " city #{city.index}" : ''
            unless @game.city_in_track_rights?(entity, hex)
              raise GameError, "Cannot place token on #{hex.name} because it is outside #{entity.name}'s track rights zone"
            end

            if @game.loading ||
               (respond_to?(:loading_recorded_token_action?, true) && loading_recorded_token_action?(entity)) ||
               @game.token_graph_for_entity(entity).connected_nodes(entity)[city]
              return
            end

            raise GameError, "Cannot place token on #{hex.name}#{city_string} because it is not connected"
          end
        end
      end
    end
  end
end
