# frozen_string_literal: true

require_relative '../../../step/token'

module Engine
  module Game
    module G18Texas
      module Step
        class Token < Engine::Step::Token
          def actions(entity)
            normal_actions = super
            return normal_actions unless normal_actions.empty?

            can_use_private_token?(entity) ? %w[pass] : []
          end

          def process_place_token(action)
            super

            hex = action.city.hex
            @game.remove_private_ability!(:token, hex, "all unreserved slots in #{hex.name} are filled")
          end

          private

          def can_use_private_token?(entity)
            entity == current_entity && !@round.tokened && @game.abilities(entity, :token)
          end
        end
      end
    end
  end
end
