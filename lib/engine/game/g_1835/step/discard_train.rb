# frozen_string_literal: true

module Engine
  module Game
    module G1835
      module Step
        class DiscardTrain < Engine::Step::DiscardTrain
          def crowded_corps
            return super unless prussian_exchange_open?

            super.reject { |entity| entity == @game.prussian }
          end

          def prussian_exchange_open?
            @round.steps.any? { |step| step.is_a?(MinorExchange) && step.active? }
          end
        end
      end
    end
  end
end
