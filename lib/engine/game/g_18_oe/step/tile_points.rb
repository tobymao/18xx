# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module TilePoints
        def round_state
          super.merge(tile_points_used: 0, home_connectable_at_start: false)
        end

        def setup
          super
          @round.tile_points_used = 0
          @round.home_connectable_at_start = false
        end

        def lay_tile_action(action, entity: nil, spender: nil)
          operator = spender || action.entity
          tile = action.tile
          old_tile = action.hex.tile
          points_cost = tile_points_cost(operator, action)
          points_available = remaining_tile_points(operator)
          raise GameError, 'Cannot lay an upgrade now' if tile.color != :yellow && points_cost > points_available
          raise GameError, 'Cannot lay a yellow now' if tile.color == :yellow && points_cost > points_available

          @round.home_connectable_at_start = home_connectable?(operator) if @round.laid_hexes.empty?
          tile.rotate!(action.rotation)
          action.extra_cost = cross_water_fee(action, operator) unless @game.loading
          lay_tile(action, extra_cost: action.extra_cost || 0, entity: entity, spender: spender)
          @game.after_lay_tile(operator, old_tile, tile)
          @game.fulfill_patronage!(operator, action.hex)
          if track_upgrade?(old_tile, tile, action.hex)
            @round.upgraded_track = true
            @round.num_upgraded_track += 1
          end
          @round.num_laid_track += 1
          @round.laid_hexes << action.hex
          @round.tile_points_used += points_cost
        end

        def pay_tile_cost!(entity_or_entities, tile, rotation, hex, spender, cost, extra_cost)
          @game.check_reserved_train_funds!(spender, cost)
          super
        end

        def tile_points_cost(operator, action)
          @game.tile_point_cost(operator, old_tile: action.hex.tile)
        end

        def potential_tile_colors(entity, hex)
          entity = tile_lay_operator(entity)
          colors = super
          colors << :green if right_of_way?(entity, hex)
          colors
        end

        def legal_tile_rotation?(entity_or_entities, hex, tile)
          entity_or_entities = tile_lay_operator(entity_or_entities)
          return false unless super
          return true if @game.phase.tiles.include?(tile.color)

          @game.home_connectable?(Array(entity_or_entities).first, 0, laid: { hex => tile })
        end

        def hex_neighbor_exists?(entity, hex, edge)
          super || @game.out_of_play_edge?(hex, edge)
        end

        def get_tile_lay(entity)
          @game.tile_point_budget(entity)
        end

        def tracker_available_hex(entity, hex)
          return nil unless @game.hex_within_national_region?(entity, hex)
          return nil if @game.brandt_blocked?(entity, hex)

          connected = hex_neighbors(entity, hex)
          return nil unless connected

          return nil if hex.tile.color == :blue

          points_available = remaining_tile_points(entity)
          cost = @game.tile_point_cost(entity, old_tile: hex.tile)
          return nil if cost > points_available && !right_of_way?(entity, hex)

          connected
        end

        private

        def home_connectable?(entity)
          points = remaining_tile_points(entity)
          @game.right_of_way_open?(entity, points) && @game.home_connectable?(entity, points)
        end

        def tile_lay_operator(entity_or_entities)
          entity = Array(entity_or_entities).first
          entity.company? ? @round.current_operator : entity_or_entities
        end

        def right_of_way?(entity, hex)
          return false unless hex.tile.color == :yellow
          return false unless hex.tile.cities.empty?

          right_of_way_available?(entity)
        end

        def right_of_way_available?(entity)
          @game.right_of_way_open?(entity, remaining_tile_points(entity)) &&
            entity.tokens.first&.city &&
            (@game.loading || (!@round.home_connectable_at_start && !home_connectable?(entity)))
        end

        def remaining_tile_points(entity)
          get_tile_lay(entity) - @round.tile_points_used
        end

        def cross_water_fee(action, entity = action.entity)
          fee = @game.cross_water_tile_fee(entity, action.hex, action.tile)
          return fee if !action.extra_cost || action.extra_cost == fee

          raise GameError, "Cross-water fee is #{@game.format_currency(fee)}, not #{@game.format_currency(action.extra_cost)}"
        end
      end
    end
  end
end
