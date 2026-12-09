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
            if minor
              region = @game.region_for_hex(hex)

              raise GameError, "Region #{region} is not available" unless @game.region_available?(region)

              token.price = @game.home_token_cost(action.entity, region)
              top_up_home_token!(action.entity, token.price)
              @game.claim_region!(action.entity, region)
            end

            super

            return unless minor

            @game.fulfill_patronage!(action.entity, hex, lowest: true)
          end

          private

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

          # RB 9.1: the owning player pays what the minor's treasury lacks for its home token.
          def top_up_home_token!(minor, price)
            missing = price - minor.cash
            return unless missing.positive?

            owner = minor.owner
            owner.spend(missing, minor)
            @game.log << "#{owner.name} tops up #{@game.format_currency(missing)} for #{minor.name}'s home token"
          end
        end
      end
    end
  end
end
