# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEFRSP
      class Game < G18OE::Game
        include_meta(G18OEFRSP::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[west].freeze
        RED_ZONE_TILES = { 'M28' => 'London', 'P39' => 'Berlin', 'AE46' => 'Constantinople' }.freeze
        RED_ZONE_PORTS = { 'M28' => { 0 => { port: :public } } }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Paris London Madrid].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[FR SP].freeze
        OPENING_PACKET = [%w[PeC], %w[SHTC], %w[WCF], %w[HMLC], %w[D F], %w[H M]].freeze

        PORT_AUTHORITIES = { north_sea: 4, mediterranean: 6 }.freeze
        PORT_AUTHORITY_LIMIT = 2

        PATRONAGE_DRAWS = [{ group: :green, zones: %w[S], count: 3 }, { group: :yellow, zones: %w[F], count: 2 }].freeze
      end
    end
  end
end
