# frozen_string_literal: true

require_relative '../../player'

module Engine
  module Game
    module G1892CT
      class Player < Engine::Player
        attr_reader :loans

        def initialize(id, name)
          @loans = []
          super
        end
      end
    end
  end
end
