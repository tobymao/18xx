# frozen_string_literal: true

require_relative '../../../step/bankrupt'

module Engine
  module Game
    module G1832
      module Step
        class Bankrupt < Engine::Step::Bankrupt
          def process_bankrupt(action)
            super

            @round.steps.each { |step| step.pass! unless step.is_a?(PriceProtection) } unless @game.sell_queue.empty?
          end
        end
      end
    end
  end
end
