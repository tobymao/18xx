# frozen_string_literal: true

require_relative '../../../step/issue_shares'

module Engine
  module Game
    module G18Cuba
      module Step
        class IssueShares < Engine::Step::IssueShares
          def actions(entity)
            return [] if @round.step_passed?(Engine::Step::Route)

            super
          end

          def blocks?
            false
          end

          def process_sell_shares(action)
            @game.sell_shares_and_change_price(action.bundle)
            pass!
          end
        end
      end
    end
  end
end
