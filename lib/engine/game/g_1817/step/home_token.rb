# frozen_string_literal: true

require_relative '../../../step/home_token'

module Engine
  module Game
    module G1817
      module Step
        class HomeToken < Engine::Step::HomeToken
          def active_entities
            pending_entity.owner ? super : [pending_entity, @round.last_to_act]
          end

          def override_entities
            [pending_entity]
          end
        end
      end
    end
  end
end
