# frozen_string_literal: true

require_relative '../../../action/skip'

module Engine
  module Game
    module G18OE
      module Step
        module SkipAutoAction
          def auto_actions(entity)
            return [Engine::Action::Skip.new(entity)] if entity == current_entity && actions(entity) == %w[skip]

            super
          end

          def process_skip(action)
            log_skip(action.entity)
            pass!
          end
        end
      end
    end
  end
end
