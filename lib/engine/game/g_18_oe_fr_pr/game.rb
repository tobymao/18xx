# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEFRPR
      class Game < G18OE::Game
        include_meta(G18OEFRPR::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[west east].freeze
        EXTRA_HEXES = %w[M28].freeze
        RED_ZONE_TILES = {
          'X23' => 'Madrid',
          'V39' => 'Napoli',
          'P51' => 'Wien',
          'I66' => 'Sankt-Peterburg',
        }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Sankt-Peterburg Wien].freeze
        ORIENT_EXPRESS_DESTINATIONS = ['New York', 'North Africa & The Americas'].freeze

        TRACK_RIGHTS_ZONES = %w[FR PHS].freeze
        MIN_REMAINING_REGIONALS = 7
        OPENING_PACKET = [%w[PeC], %w[WS], %w[BBBT], %w[CCTC WCF], %w[C F], %w[J M]].freeze

        PORT_AUTHORITIES = { north_sea: 4, mediterranean: 2 }.freeze

        PATRONAGE_DRAWS = [{ group: :pink, zones: %w[P], count: 2 }, { group: :yellow, zones: %w[F], count: 2 }].freeze
      end
    end
  end
end
