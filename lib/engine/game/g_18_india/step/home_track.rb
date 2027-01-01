# frozen_string_literal: true

require_relative '../../../step/home_token'
require_relative '../../../step/tracker'

module Engine
  module Game
    module G18India
      module Step
        class HomeTrack < Engine::Step::HomeToken
          include Engine::Step::Tracker

          ACTIONS = %w[lay_tile place_token].freeze

          def round_state
            super.merge(pending_tokens: [])
          end

          def actions(entity)
            return [] unless entity == pending_entity
            return %w[place_token] unless placing_gipr_home?

            actions = []
            actions << 'place_token' if any_open_cities?
            actions << 'lay_tile' if any_town_hex?

            actions
          end

          def placing_gipr_home?
            pending_entity == @game.gipr && token.corporation == @game.gipr && !placing_on_two_city_home_hex?
          end

          def any_open_cities?
            !@game.open_city_hexes.empty?
          end

          def any_town_hex?
            !@game.town_to_green_city_hexes.empty?
          end

          def description
            return super unless placing_gipr_home?

            "Lay home token in open city or upgrade town for #{pending_entity.name}"
          end

          def placing_on_two_city_home_hex?
            hexes = pending_token[:hexes]
            hexes&.one? && @game.two_city_home_hex?(hexes.first)
          end

          def available_city?(_entity, city)
            !placing_on_two_city_home_hex? || @game.home_hex_cities_for(token.corporation, city.hex).include?(city)
          end

          def can_replace_token?(entity, slot_token)
            placing_on_two_city_home_hex? && available_city?(entity, slot_token.city)
          end

          def process_place_token(action)
            return super unless placing_on_two_city_home_hex?

            city = action.city
            if !available_hex(action.entity, city.hex) || !available_city?(action.entity, city)
              raise GameError, "Cannot place token on #{city.hex.name} city #{city.index}"
            end

            @game.place_token_on_home_hex!(token, city)
            @round.pending_tokens.shift
          end

          def process_lay_tile(action)
            lay_tile(action)

            place_token(
              action.entity,
              action.tile.cities[0],
              token,
              connected: false,
              extra_action: true
            )

            @round.pending_tokens.shift
          end

          def auto_actions(entity)
            return unless placing_on_two_city_home_hex?

            cities = @game.home_hex_cities_for(token.corporation, pending_token[:hexes].first)
            return unless cities.one?

            [Engine::Action::PlaceToken.new(entity, city: cities.first, tokener: token.corporation)]
          end

          def hex_neighbors(_entity, hex)
            pending_token[:hexes].include?(hex)
          end

          def available_hex(_entity, hex)
            pending_token[:hexes].include?(hex)
          end

          def legal_tile_rotation?(_entity, hex, tile)
            old_tile = hex.tile
            all_new_exits_valid = tile.exits.all? { |edge| hex.neighbors[edge] }
            return false unless all_new_exits_valid

            (old_tile.exits - tile.exits).empty?
          end

          def potential_tiles(_entity_or_entities, hex)
            return [] unless @game.town_to_green_city_hexes.include?(hex)

            @game.tiles.select { |t| %w[13 12 206 205].include?(t.name) }.uniq(&:name)
          end
        end
      end
    end
  end
end
