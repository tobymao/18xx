# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G18VA
      module Step
        class Dividend < Engine::Step::Dividend
          def holder_for_corporation(_entity)
            # Incremental corps DON'T get paid from IPO shares.
            @game.share_pool
          end
        end
      end
    end
  end
end
