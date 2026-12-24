# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/medium_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEUKFRSP
      class Game < G18OE::Game
        include_meta(G18OEUKFRSP::Meta)
        include G18OE::Scenario
        include G18OE::MediumScenario

        MAP_BOARDS = %i[west].freeze
        RED_ZONE_TILES = { 'P39' => 'Berlin', 'AE46' => 'Constantinople' }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Paris London Madrid].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[UK FR SP].freeze
        OPENING_PACKET = [%w[PeC], %w[SHTC WCF], %w[HMLC SML], %w[B C], %w[D F], %w[H M]].freeze

        PORT_AUTHORITIES = { north_sea: 8, mediterranean: 8 }.freeze
        PORT_AUTHORITY_LIMIT = 2

        PATRONAGE_DRAWS = [
          { group: :green, zones: %w[S], count: 3 },
          { group: :yellow, zones: %w[F], count: 2 },
          { group: :pink, zones: %w[U], count: 1 },
        ].freeze
      end
    end
  end
end
