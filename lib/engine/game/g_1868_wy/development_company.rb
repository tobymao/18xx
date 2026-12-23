# frozen_string_literal: true

module Engine
  module Game
    module G1868WY
      class DevelopmentCompany < Engine::Minor
        def initialize(player:, **)
          @owner = player

          super(tokens: [], color: :black, **)
        end

        def spender
          @owner
        end
      end
    end
  end
end
