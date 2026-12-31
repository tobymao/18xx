# frozen_string_literal: true

require_relative '../../g_1822/step/special_token'

module Engine
  module Game
    module G1822Africa
      module Step
        class SpecialToken < G1822::Step::SpecialToken
          def process_place_token(action)
            super

            return unless action.entity.id == @game.class::COMPANY_GOLD_MINE

            @game.gold_mine_token = @game.gold_mine_corp.tokens.first
          end

          def adjust_token_price_ability!(_entity, _token, _hex, _city, special_ability: nil)
            return super unless special_ability&.owner&.id == @game.class::COMPANY_GOLD_MINE

            [@game.gold_mine_corp.tokens.first, special_ability]
          end
        end
      end
    end
  end
end
