# frozen_string_literal: true

module Engine
  module Game
    module G1835
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          def can_entity_buy_train?(entity)
            super || entity.minor?
          end

          def must_buy_train?(entity)
            return false if entity.minor?

            super
          end
        end
      end
    end
  end
end
