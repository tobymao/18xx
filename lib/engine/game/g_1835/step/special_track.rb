# frozen_string_literal: true

module Engine
  module Game
    module G1835
      module Step
        class SpecialTrack < Engine::Step::SpecialTrack
          def process_lay_tile(action)
            super
            @game.after_tile_lay
          end
        end
      end
    end
  end
end
