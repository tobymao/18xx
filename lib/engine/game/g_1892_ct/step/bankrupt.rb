# frozen_string_literal: true

require_relative '../../../step/bankrupt'

module Engine
  module Game
    module G1892CT
      module Step
        class Bankrupt < Engine::Step::Bankrupt
          def process_bankrupt(action)
            super
            @game.end_game!(:bankrupt)
          end
        end
      end
    end
  end
end
