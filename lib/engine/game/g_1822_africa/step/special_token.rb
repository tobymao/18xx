# frozen_string_literal: true

require_relative '../../g_1822/step/special_token'

module Engine
  module Game
    module G1822Africa
      module Step
        class SpecialToken < G1822::Step::SpecialToken
          def adjust_token_price_ability!(_entity, _token, _hex, _city, special_ability: nil)
            [@game.gold_mine_token, special_ability]
          end
        end
      end
    end
  end
end
