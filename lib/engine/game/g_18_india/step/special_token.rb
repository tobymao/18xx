# frozen_string_literal: true

require_relative '../../../step/special_token'

module Engine
  module Game
    module G18India
      module Step
        class SpecialToken < Engine::Step::SpecialToken
          def process_place_token(action)
            @game.hold_last_slot_for_home_token!(action.city, @game.token_owner(action.entity))
            super
          end
        end
      end
    end
  end
end
