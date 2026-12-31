# frozen_string_literal: true

require_relative '../../../step/buy_train'
require_relative 'buyable_trains'

module Engine
  module Game
    module G18Mag
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          include G18Mag::Step::BuyableTrains

          def actions(entity)
            return [] if entity != current_entity || entity.corporation? || buyable_trains(entity).empty?
            return %w[buy_train pass] if can_buy_train?(entity)

            []
          end

          def log_skip(entity)
            super unless entity.corporation?
          end
        end
      end
    end
  end
end
