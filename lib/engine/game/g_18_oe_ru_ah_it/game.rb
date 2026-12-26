# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/medium_scenario'
require_relative '../g_18_oe_ru_ah/game'
require_relative 'meta'

module Engine
  module Game
    module G18OERUAHIT
      class Game < G18OE::Game
        include_meta(G18OERUAHIT::Meta)
        include G18OE::Scenario
        include G18OE::MediumScenario

        MAP_BOARDS = %i[west east].freeze
        RED_ZONE_TILES = {
          'O56' => 'Berlin',
          'T37' => 'Paris',
          'R49' => 'München',
        }.freeze
        ORIENT_EXPRESS_ORIGINS = ['Finland', 'Sankt-Peterburg', 'Paris', 'North Africa & The Americas'].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[RU AH IT BRS].freeze
        MIN_REMAINING_REGIONALS = 10
        BALKAN_ZONES = %w[GR OTT].freeze
        NATIONAL_REGION_HEXES = G18OERUAH::Game::NATIONAL_REGION_HEXES.merge(
          'BRS' => G18OE::Map::BALKAN_REGION_HEXES['BRS'],
          'GR' => G18OE::Map::BALKAN_REGION_HEXES['GR'],
          'OTT' => (G18OE::Map::BALKAN_REGION_HEXES['OTT'] + %w[AB87 AH87]).freeze,
        ).freeze
        NATIONAL_SERVICE_ZONES = { 'BRS' => %w[GR OTT] }.freeze
        CORPORATIONS_TRACK_RIGHTS = G18OERUAH::Game::CORPORATIONS_TRACK_RIGHTS.merge('BJV' => 'BRS', 'DSJ' => 'BRS').freeze
        RELOCATED_REGIONALS = G18OERUAH::Game::RELOCATED_REGIONALS.merge('BJV' => 'W74', 'DSJ' => 'W64').freeze
        TRACK_RIGHTS_COST = G18OE::Game::TRACK_RIGHTS_COST.merge('BRS' => 10).freeze
        TRACK_RIGHTS_ZONE_NAMES = G18OE::Game::TRACK_RIGHTS_ZONE_NAMES.merge('BRS' => 'Bulgaria, Romania, Serbia').freeze
        ZONE_DISCOUNT_ZONES = (G18OE::Game::ZONE_DISCOUNT_ZONES + ['BRS']).freeze

        OPENING_PACKET = [%w[RSC], %w[WS], %w[SHTC CCTC], %w[HMLC BBE], %w[D E], %w[F G], %w[K L]].freeze

        PORT_AUTHORITIES = { north_sea: 0, mediterranean: 4 }.freeze

        PATRONAGE_DRAWS = [
          { group: :green, zones: %w[R], count: 3 },
          { group: :green, zones: %w[I], count: 2 },
          { group: :yellow, zones: %w[A], count: 2 },
          { group: :white, zones: %w[B O], count: 3 },
        ].freeze
      end
    end
  end
end
