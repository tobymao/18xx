# frozen_string_literal: true

require_relative '../../../step/home_token'

module Engine
  module Game
    module GFrost1831
      module Step
        class HomeToken < Engine::Step::HomeToken
          def ipo_type(_entity)
            nil
          end

          def process_place_token(action)
            super
            @game.remove_faction_base_icon!(action.city.hex)
          end
        end
      end
    end
  end
end
