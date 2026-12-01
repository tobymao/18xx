# frozen_string_literal: true

require_relative '../../../step/home_token'

module Engine
  module Game
    module G18OE
      module Step
        class HomeToken < Engine::Step::HomeToken
          def process_place_token(action)
            home = token
            price = home.price
            minor = home.corporation.type == :minor
            hex = action.city.hex
            if minor
              region = @game.region_for_hex(hex)

              raise GameError, "Region #{region} is not available" unless @game.region_available?(region)

              token.price = @game.track_rights_cost(region)
              @game.claim_region!(action.entity, region)
            else
              home.price = 0
            end

            super

            return unless minor

            @game.fulfill_patronage!(action.entity, hex, lowest: true)
          ensure
            home.price = price if home && !minor
          end
        end
      end
    end
  end
end
