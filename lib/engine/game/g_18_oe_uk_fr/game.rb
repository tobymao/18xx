# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OEUKFR
      class Game < G18OE::Game
        include_meta(G18OEUKFR::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[west].freeze
        RED_ZONE_TILES = { 'X23' => 'Madrid', 'P39' => 'Berlin', 'AE46' => 'Constantinople' }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Paris London].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[UK FR].freeze
        OPENING_PACKET = [%w[PeC], %w[SHTC], %w[CCTC], %w[WCF], %w[C H], %w[K M]].freeze

        PORT_AUTHORITIES = { north_sea: 4, mediterranean: 6 }.freeze
        PORT_AUTHORITY_LIMIT = 2

        PATRONAGE_DRAWS = [{ group: :yellow, zones: %w[F], count: 2 }, { group: :pink, zones: %w[U], count: 2 }].freeze
      end
    end
  end
end
