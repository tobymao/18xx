# frozen_string_literal: true

module Engine
  module Game
    module G18OE
      module Step
        module MergeSteps
          private

          def buy_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::BuySellParShares) }
          end

          def merge_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::MergeMinor) }
          end

          def offer_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::MergeOffer) }
          end
        end
      end
    end
  end
end
