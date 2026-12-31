# frozen_string_literal: true

require_relative '../../../step/special_buy_train'
require_relative 'buyable_trains'

module Engine
  module Game
    module G18Mag
      module Step
        class SpecialBuyTrain < Engine::Step::SpecialBuyTrain
          include G18Mag::Step::BuyableTrains
        end
      end
    end
  end
end
