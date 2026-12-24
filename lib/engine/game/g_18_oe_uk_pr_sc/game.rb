# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/medium_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEUKPRSC
      class Game < G18OE::Game
        include_meta(G18OEUKPRSC::Meta)
        include G18OE::Scenario
        include G18OE::MediumScenario

        MAP_BOARDS = %i[west east].freeze
        RED_ZONE_TILES = {
          'N31' => 'Paris',
          'U42' => 'Napoli',
          'P51' => 'Wien',
          'I66' => 'Sankt-Peterburg',
        }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Sankt-Peterburg Wien].freeze
        ORIENT_EXPRESS_DESTINATIONS = ['New York'].freeze

        TRACK_RIGHTS_ZONES = %w[UK PHS SC].freeze
        OPENING_PACKET = [%w[RSC], %w[WS HMLC], %w[BBE SML], %w[C D], %w[F H], %w[K L]].freeze

        PORT_AUTHORITIES = { north_sea: 8, mediterranean: 0 }.freeze

        PATRONAGE_DRAWS = [{ group: :pink, zones: %w[U P], count: 4 }, { group: :green, zones: %w[N], count: 1 }].freeze
      end
    end
  end
end
