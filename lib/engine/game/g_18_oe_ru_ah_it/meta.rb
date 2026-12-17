# frozen_string_literal: true

require_relative '../meta'
require_relative '../g_18_oe/meta'

module Engine
  module Game
    module G18OERUAHIT
      module Meta
        include Game::Meta
        include G18OE::Meta
        include G18OE::ScenarioMeta

        DEPENDS_ON = '18OE Russia-Austria-Hungary Scenario'
        GAME_TITLE = '18OE Russia-Austria-Hungary-Italy Scenario'
        PLAYER_RANGE = [2, 4].freeze
        OPTIONAL_RULES = G18OE::ScenarioMeta.optional_rules(PLAYER_RANGE)

        def self.fs_name
          @fs_name ||= 'g_18_oe_ru_ah_it'
        end
      end
    end
  end
end
