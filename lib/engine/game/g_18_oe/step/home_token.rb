# frozen_string_literal: true

require_relative '../../../step/home_token'

module Engine
  module Game
    module G18OE
      module Step
        class HomeToken < Engine::Step::HomeToken
          def process_place_token(action)
            check_right_of_way_home!(action) unless @game.loading
            minor = action.entity.type == :minor
            hex = action.city.hex
            return place_relocated_token(action) if !minor || @game.minor_region_claimed?(action.entity)

            region = @game.region_for_hex(hex)

            raise GameError, "Region #{region} is not available" unless @game.region_available?(region)

            cost = @game.track_rights_cost(region)
            if cost > action.entity.cash
              raise GameError, "#{action.entity.name} cannot afford the #{@game.format_currency(cost)} #{region} track rights"
            end

            charter_price = token.price
            token.price = cost

            begin
              super
            rescue StandardError
              token.price = charter_price
              raise
            end

            @game.claim_region!(action.entity, region)
            @game.fulfill_patronage!(action.entity, hex, lowest: true)
          end

          private

          def place_relocated_token(action)
            placed_token = token
            charter_price = placed_token.price
            corporation = placed_token.corporation
            city = action.city
            hex = city.hex

            unless available_hex(action.entity, hex)
              raise GameError, "Cannot place token on #{hex.name} as the hex is not available"
            end

            if hex.tile.cities.any? { |c| c.tokened_by?(corporation) }
              raise GameError, "#{corporation.name} cannot lay token - already has a token on #{hex.id}"
            end

            unless city.get_slot(corporation)
              raise GameError, "#{corporation.name} cannot lay token - no token slots available on #{hex.id}"
            end

            placed_token.price = 0
            place_token(corporation, city, placed_token, connected: false, extra_action: true, check_tokenable: false)
            @round.pending_tokens.shift
          ensure
            placed_token.price = charter_price if placed_token
          end

          def check_right_of_way_home!(action)
            corporation = token.corporation
            cities = action.city.hex.tile.cities
            return unless available_hex(action.entity, action.city.hex)
            return if token != corporation.tokens.first || cities.size < 2
            return if @game.right_of_way_home_cities(corporation, cities, right_of_way_points(corporation)).include?(action.city)

            raise GameError, "#{corporation.name} must choose a home station that connects without Right-of-Way"
          end

          def right_of_way_points(corporation)
            points = @game.tile_point_budget(corporation)
            return points if !@round.respond_to?(:tile_points_used) || @round.current_operator != corporation

            points - @round.tile_points_used
          end
        end
      end
    end
  end
end
