# frozen_string_literal: true

require_relative '../../../step/track'

module Engine
  module Game
    module G18Texas
      module Step
        class Track < Engine::Step::Track
          def process_lay_tile(action)
            super
            return unless action.tile.name == '511'

            hex = action.hex
            @game.remove_private_ability!(:tile_lay, hex, "#{hex.name} is already upgraded to green")
          end
        end
      end
    end
  end
end
