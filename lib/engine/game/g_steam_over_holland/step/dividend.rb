# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module GSteamOverHolland
      module Step
        class Dividend < Engine::Step::Dividend
          DIVIDEND_TYPES = %i[payout withhold].freeze

          def pass!
            super

            @round.steps.find { |s| s.is_a?(GSteamOverHolland::Step::IssueShares) }.dividend_step_passes
          end
        end
      end
    end
  end
end
