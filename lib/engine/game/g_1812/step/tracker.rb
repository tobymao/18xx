# frozen_string_literal: true

module Engine
  module Game
    module G1812
      module Tracker
        def lay_tile(action, extra_cost: 0, entity: nil, spender: nil)
          super
          @game.remove_used_tile_lay_abilities!(action.hex)
        end
      end
    end
  end
end
