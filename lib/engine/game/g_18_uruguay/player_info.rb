# frozen_string_literal: true

module Engine
  module Game
    module G18Uruguay
      class PlayerInfo < Engine::PlayerInfo
        def round
          return "#{round_name} #{turn}.#{round_no}" if round_name == Round::Nationalization.short_name

          super
        end
      end
    end
  end
end
