# frozen_string_literal: true

require_relative '../../share'

module Engine
  module Game
    module G1832
      class Share < Engine::Share
        def id
          @original_id || super
        end

        def convert_to_vice_president_cert!(system)
          @original_id = id
          @corporation = system
          @president = false
          @percent /= 2
        end
      end
    end
  end
end
