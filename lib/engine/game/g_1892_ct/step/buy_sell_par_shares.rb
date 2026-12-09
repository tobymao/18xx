# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G1892CT
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def can_buy_multiple?(entity, corporation, owner)
            super &&
              corporation.president?(entity) &&
              shares_bought_this_turn(corporation) < @game.multiple_buy_president_shares
          end

          def shares_bought_this_turn(corporation)
            @round.current_actions.sum do |action|
              action.is_a?(Action::BuyShares) && action.bundle.corporation == corporation ? action.bundle.num_shares : 0
            end
          end
        end
      end
    end
  end
end
