# frozen_string_literal: true

require 'view/game/g_1892_ct/auction_round'
require 'view/game/g_1892_ct/bank_round'
require 'view/game/g_1892_ct/loan_round'
require 'view/game/g_1892_ct/stock_round'
require 'view/game/map'

module View
  module Game
    module G1892CT
      class RoundView < Snabberb::Component
        MAP_ACTIONS = %w[place_token lay_tile remove_token].freeze

        needs :game

        def render
          case @game.round.g1892ct_view
          when :loan_round
            h(LoanRound, game: @game)
          when :bank_round
            h(BankRound, game: @game)
          when :auction_round
            h(AuctionRound, game: @game)
          when :stock_round
            map_action? ? h(Map, game: @game) : h(StockRound, game: @game)
          end
        end

        def map_action?
          round = @game.round
          (round.actions_for(round.active_step&.current_entity) || []).intersect?(MAP_ACTIONS)
        end
      end
    end
  end
end
