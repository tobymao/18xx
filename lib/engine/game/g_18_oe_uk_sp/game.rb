# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEUKSP
      class Game < G18OE::Game
        include_meta(G18OEUKSP::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[west].freeze
        RED_ZONE_TILES = { 'W24' => 'Paris', 'L37' => 'Berlin', 'AE46' => 'Constantinople' }.freeze
        RED_ZONE_PORTS = { 'L37' => { 2 => { port: :public } } }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Madrid London].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[UK SP].freeze
        OPENING_PACKET = [%w[RSC], %w[WS], %w[SHTC], %w[HMLC], %w[B D], %w[F H]].freeze

        PORT_AUTHORITIES = { north_sea: 4, mediterranean: 6 }.freeze
        PORT_AUTHORITY_LIMIT = 2

        PATRONAGE_DRAWS = [{ group: :green, zones: %w[S], count: 3 }, { group: :pink, zones: %w[U], count: 2 }].freeze
      end
    end
  end
end
