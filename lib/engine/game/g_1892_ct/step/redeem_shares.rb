# frozen_string_literal: true

require_relative '../../../step/issue_shares'

module Engine
  module Game
    module G1892CT
      module Step
        class RedeemShares < Engine::Step::IssueShares
          def description
            'Redeem Shares'
          end

          def pass_description
            'Skip (Redeem)'
          end
        end
      end
    end
  end
end
