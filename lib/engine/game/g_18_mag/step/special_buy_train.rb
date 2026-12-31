# frozen_string_literal: true

require_relative '../../../step/special_buy_train'

module Engine
  module Game
    module G18Mag
      module Step
        class SpecialBuyTrain < Engine::Step::SpecialBuyTrain
          def buyable_trains(entity)
            @round.active_step.buyable_trains(entity)
          end
        end
      end
    end
  end
end
