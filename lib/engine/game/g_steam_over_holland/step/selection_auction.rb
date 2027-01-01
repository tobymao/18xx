# frozen_string_literal: true

require_relative '../../../step/selection_auction'

module Engine
  module Game
    module GSteamOverHolland
      module Step
        class SelectionAuction < Engine::Step::SelectionAuction
          def all_passed!
            company = @companies.shift
            @log << "All players pass on #{company.name[3..-1]}. Company is removed from the game."
            @auctioning = nil
            post_win_bid(nil, company)
          end
        end
      end
    end
  end
end
