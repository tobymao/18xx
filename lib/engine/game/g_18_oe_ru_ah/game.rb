# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OERUAH
      class Game < G18OE::Game
        include_meta(G18OERUAH::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[east].freeze
        RED_ZONE_TILES = {
          'O56' => 'Berlin',
          'AB57' => 'Napoli',
          'R49' => 'München',
        }.freeze
        RED_ZONE_PORTS = { 'AB57' => { 4 => { port: :public } } }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Berlin Sankt-Peterburg].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[RU AH].freeze
        BALKAN_ZONES = %w[BRS OTT GR].freeze
        NATIONAL_REGION_HEXES = G18OE::Game::NATIONAL_REGION_HEXES.merge(
          'AH' => (G18OE::Game::NATIONAL_REGION_HEXES['AH'] + %w[R49]).freeze,
          'PHS' => (G18OE::Game::NATIONAL_REGION_HEXES['PHS'] - %w[R49]).freeze,
        ).freeze
        CORPORATIONS_TRACK_RIGHTS = G18OE::Game::CORPORATIONS_TRACK_RIGHTS.merge('KBS' => 'AH').freeze
        RELOCATED_REGIONALS = { 'KBS' => 'R49' }.freeze

        OPENING_PACKET = [%w[RSC], %w[HMLC], %w[BBE], %w[E F], %w[G L]].freeze

        PORT_AUTHORITIES = { north_sea: 0, mediterranean: 3 }.freeze

        PATRONAGE_DRAWS = [
          { group: :green, zones: %w[R], count: 3 },
          { group: :yellow, zones: %w[A], count: 2 },
          { group: :white, zones: %w[B O], count: 3 },
        ].freeze
      end
    end
  end
end
