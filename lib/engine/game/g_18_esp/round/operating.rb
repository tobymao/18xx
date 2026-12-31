# frozen_string_literal: true

require_relative '../../../round/operating'

module Engine
  module Game
    module G18ESP
      module Round
        class Operating < Engine::Round::Operating
          def auto_actions
            return super if @steps.any? { |step| step.is_a?(G18ESP::Step::Acquire) && step.acted }
            return super unless @game.check_for_destination_connection?(@current_operator)

            [Engine::Action::DestinationConnection.new(@current_operator, corporations: [@current_operator])]
          end
        end
      end
    end
  end
end
