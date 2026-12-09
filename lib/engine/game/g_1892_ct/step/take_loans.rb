# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1892CT
      module Step
        class TakeLoans < Engine::Step::Base
          ACTIONS = %w[pass].freeze

          def description
            'Take Loans'
          end

          def actions(entity)
            return [] unless entity == current_entity

            ACTIONS
          end

          def process_pass(action)
            log_pass(action.entity)
            @round.next_entity_index!
            pass! if @round.entity_index.zero?
          end
        end
      end
    end
  end
end
