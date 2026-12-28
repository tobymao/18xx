# frozen_string_literal: true

require_relative '../g_18_oe/game'
require_relative '../g_18_oe/scenario'
require_relative '../g_18_oe/short_scenario'
require_relative 'meta'

module Engine
  module Game
    module G18OERUSC
      class Game < G18OE::Game
        include_meta(G18OERUSC::Meta)
        include G18OE::Scenario
        include G18OE::ShortScenario

        MAP_BOARDS = %i[west east].freeze
        RED_ZONE_TILES = {
          'N57' => 'Berlin',
          'M28' => 'London',
        }.freeze
        ORIENT_EXPRESS_ORIGINS = %w[Berlin Sankt-Peterburg].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze

        TRACK_RIGHTS_ZONES = %w[RU SC].freeze
        BALKAN_ZONES = %w[BRS OTT].freeze
        OPENING_PACKET = [%w[RSC], %w[WS], %w[CCTC], %w[BBE], %w[E G], %w[K L]].freeze

        PORT_AUTHORITIES = { north_sea: 3, mediterranean: 3 }.freeze

        PATRONAGE_DRAWS = [{ group: :green, zones: %w[R N], count: 5 }, { group: :white, zones: %w[B O], count: 3 }].freeze
      end
    end
  end
end
