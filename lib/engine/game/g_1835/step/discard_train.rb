# frozen_string_literal: true

module Engine
  module Game
    module G1835
      module Step
        class DiscardTrain < Engine::Step::DiscardTrain
          def crowded_corps
            corps = super
            corps = corps.reject { |entity| entity == @game.prussian } if @round.prussian_exchange_pending

            corps
          end
        end
      end
    end
  end
end
