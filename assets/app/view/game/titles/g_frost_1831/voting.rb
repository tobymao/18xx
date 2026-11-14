# frozen_string_literal: true

require 'view/game/titles/g_frost_1831/market_regulation'
require 'view/game/titles/g_frost_1831/voting_factions'

module View
  module Game
    module GFrost1831
      class Voting < Snabberb::Component
        needs :game

        def render
          h(:div, [h(MarketRegulation, game: @game), h(VotingFactions, game: @game)])
        end
      end
    end
  end
end
