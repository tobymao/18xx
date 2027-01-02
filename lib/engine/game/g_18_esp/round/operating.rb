# frozen_string_literal: true

require_relative '../../../round/operating'

module Engine
  module Game
    module G18ESP
      module Round
        class Operating < Engine::Round::Operating
          def auto_actions
            step = @steps.find { |s| s.is_a?(G18ESP::Step::CheckDestinationConnection) }
            step.auto_actions(@current_operator) || super
          end
        end
      end
    end
  end
end
