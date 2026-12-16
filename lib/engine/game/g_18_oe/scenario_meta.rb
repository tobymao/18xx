# frozen_string_literal: true

require_relative 'meta'

module Engine
  module Game
    module G18OE
      module ScenarioMeta
        DEPENDS_ON = '18OE'
        GAME_IS_VARIANT_OF = G18OE::Meta
        GAME_ISSUE_LABEL = '18OE'

        def self.optional_rules(player_range)
          [
            G18OE::Meta::OPTIONAL_RULES.find { |rule| rule[:sym] == :long_endgame },
            {
              sym: :concessions,
              short_name: 'Concessions',
              desc: 'Add the scenario\'s concession cards to the opening packet (PB 6.1, 6.2)',
              players: (player_range.first..player_range.last).to_a,
            },
          ].freeze
        end
      end
    end
  end
end
