# frozen_string_literal: true

require_relative '../meta'
require_relative '../g_18_oe/meta'

module Engine
  module Game
    module G18OEUKPRSC
      module Meta
        include Game::Meta
        include G18OE::Meta
        include G18OE::ScenarioMeta

        GAME_TITLE = '18OE UK-Prussia-Scandinavia Scenario'
        PLAYER_RANGE = [2, 4].freeze
        OPTIONAL_RULES = G18OE::ScenarioMeta.optional_rules(PLAYER_RANGE)

        def self.fs_name
          @fs_name ||= 'g_18_oe_uk_pr_sc'
        end
      end
    end
  end
end
