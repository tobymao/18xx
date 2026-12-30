# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G1849
      module Step
        class Dividend < Engine::Step::Dividend
          def pass!
            super
            @game.old_operating_order = @game.corporations.sort
          end
        end
      end
    end
  end
end
