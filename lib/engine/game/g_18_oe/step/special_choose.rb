# frozen_string_literal: true

require_relative '../../../step/special_choose'
require_relative 'skip_abbreviated_round'

module Engine
  module Game
    module G18OE
      module Step
        class SpecialChoose < Engine::Step::SpecialChoose
          include SkipAbbreviatedRound

          def process_choose_ability(action)
            @game.acquire_swift_metropolitan_train!(@round.current_operator)
            @game.remove_private!(action.entity)
          end
        end
      end
    end
  end
end
