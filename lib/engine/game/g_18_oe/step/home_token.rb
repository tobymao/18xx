# frozen_string_literal: true

require_relative '../../../step/home_token'

module Engine
  module Game
    module G18OE
      module Step
        class HomeToken < Engine::Step::HomeToken
          def process_place_token(action)
            check_right_of_way_home!(action) unless @game.loading
            pending = token
            minor_placing_home_token = action.entity.type == :minor && pending == action.entity.tokens.first
            hex = action.city.hex
            if minor_placing_home_token
              region = @game.region_for_hex(hex)

              raise GameError, "Region #{region} is not available" unless @game.region_available?(region)

              cost = @game.track_rights_cost(region)
              ceiling = @game.home_token_cost_ceiling(action.entity)
              if ceiling.nil? || cost > ceiling
                raise GameError, "#{action.entity.name} cannot afford the #{@game.format_currency(cost)} #{region} track rights"
              end

              insolvent = @game.home_token_insolvent?(action.entity, region)
              if insolvent
                @game.declare_home_token_insolvency!(action.entity, region)
                pending.price = action.entity.cash
              else
                @game.pay_home_token_shortfall!(action.entity, region) if cost > action.entity.cash
                pending.price = cost
              end
              @game.claim_region!(action.entity, region)
              super
              pending.price = cost if insolvent
              @game.fulfill_patronage!(action.entity, hex, lowest: true)
            else
              charter_price = pending.price
              pending.price = 0
              begin
                super
              ensure
                pending.price = charter_price
              end
            end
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
        end
      end
    end
  end
end
