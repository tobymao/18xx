# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G18PA
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def can_buy_company?(player, company)
            !bought? && @game.num_certs(player) < @game.cert_limit(player) && super
          end

          def process_buy_company(action)
            if action.price != action.company.value || !can_buy_company?(action.entity, action.company)
              raise GameError, 'Buy an available private company at face value as the stock purchase'
            end

            super
            @round.last_to_act = action.entity
          end
        end
      end
    end
  end
end
