# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OESPIT
      class Game < G18OE::Game
        include_meta(G18OESPIT::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[west east].freeze
        RED_ZONE_TILES = {
          'X33' => 'Paris',
          'T45' => 'Berlin',
          'V63' => 'Wien',
          'R77' => 'Sankt-Peterburg',
        }.freeze
        ORIENT_EXPRESS_ORIGINS = ['New York', 'Madrid', 'Berlin'].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[SP IT BAL].freeze
        NATIONAL_REGION_HEXES = {
          'BAL' => (G18OE::Map::BALKAN_REGION_HEXES.values.flatten.uniq + %w[V63 R77 AB87 AH87]).freeze,
        }.merge(G18OE::Game::NATIONAL_REGION_HEXES).freeze
        CITY_TOWN_NATIONAL_ZONE = G18OE::Game::CITY_TOWN_NATIONAL_ZONE.merge('S76' => 'BAL', 'U78' => 'BAL').freeze
        CORPORATIONS_TRACK_RIGHTS = G18OE::Game::CORPORATIONS_TRACK_RIGHTS.merge('WW' => 'BAL', 'MKV' => 'BAL').freeze
        TRACK_RIGHTS_COST = G18OE::Game::TRACK_RIGHTS_COST.merge('BAL' => 10).freeze
        TRACK_RIGHTS_ZONE_NAMES = G18OE::Game::TRACK_RIGHTS_ZONE_NAMES.merge('BAL' => 'Balkan').freeze
        ZONE_DISCOUNT_ZONES = (G18OE::Game::ZONE_DISCOUNT_ZONES + ['BAL']).freeze
        MINOR_TRACK_RIGHTS_CHITS = G18OE::Game::MINOR_TRACK_RIGHTS_CHITS.merge('BAL' => 2).freeze
        MINOR_EXCLUDED_HOME_CITIES = [].freeze
        RELOCATED_REGIONALS = { 'WW' => 'AE72', 'MKV' => 'S76' }.freeze

        OPENING_PACKET = [%w[PeC], %w[SHTC], %w[BBE], %w[D F], %w[H L]].freeze

        PORT_AUTHORITIES = { north_sea: 3, mediterranean: 6 }.freeze
        PORT_AUTHORITY_LIMIT = 2

        PATRONAGE_DRAWS = [
          { group: :green, zones: %w[I], count: 2 },
          { group: :green, zones: %w[S], count: 3 },
          { group: :white, zones: %w[B O], count: 3 },
        ].freeze
        PATRONAGE_EXCLUDED = %w[S76].freeze
      end
    end
  end
end
