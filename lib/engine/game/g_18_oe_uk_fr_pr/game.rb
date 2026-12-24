# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/medium_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEUKFRPR
      class Game < G18OE::Game
        include_meta(G18OEUKFRPR::Meta)
        include G18OE::Scenario
        include G18OE::MediumScenario

        MAP_BOARDS = %i[west east].freeze
        RED_ZONE_TILES = {
          'X23' => 'Madrid',
          'V39' => 'Napoli',
          'P51' => 'Wien',
          'I66' => 'Sankt-Peterburg',
        }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Sankt-Peterburg Wien].freeze
        ORIENT_EXPRESS_DESTINATIONS = ['New York', 'North Africa & The Americas'].freeze

        TRACK_RIGHTS_ZONES = %w[UK FR PHS].freeze
        MIN_REMAINING_REGIONALS = 10
        ASTERISKED_ZONES_CAP = 6
        OPENING_PACKET = [%w[PeC], %w[BBBT], %w[SHTC CCTC], %w[WCF SML], %w[A B], %w[C F], %w[J M]].freeze

        PORT_AUTHORITIES = { north_sea: 6, mediterranean: 2 }.freeze

        PATRONAGE_DRAWS = [{ group: :pink, zones: %w[U P], count: 3 }, { group: :yellow, zones: %w[F], count: 2 }].freeze
      end
    end
  end
end
