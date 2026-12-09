# frozen_string_literal: true

require_relative 'entities'
require_relative 'map'
require_relative 'meta'
require_relative '../base'

module Engine
  module Game
    module G1892CT
      class Game < Game::Base
        include_meta(G1892CT::Meta)
        include Entities
        include Map

        CURRENCY_FORMAT_STR = '%s L'

        BANK_CASH = 10_000

        CERT_LIMIT = { 3 => 19, 4 => 14, 5 => 12 }.freeze

        STARTING_CASH = { 3 => 200, 4 => 150, 5 => 120 }.freeze

        CAPITALIZATION = :incremental

        MUST_SELL_IN_BLOCKS = true

        MARKET = [
          %w[90 99 109 115 124 132 141 151 180 215 260 310 375 450e],
          %w[82 95p 100 106 113 121 130 139 165 200 240 285 345 415],
          %w[75 82 89 95 103 111 120 130 155 185 225 270 320],
          %w[69 75 81 87 93 100 108 116 140 170 200 235],
          %w[64 69 74 80p 85 91 97 111 130 155 185],
          %w[59b 64 68 71 76 81 90 101 120 140],
          %w[50b 56b 62 66 70 75 83 93],
          %w[40b 50b 55b 60 64 67p 75],
          %w[30b 40b 50b 55b 60],
          %w[20b 30b 40b 50b 55b],
          %w[10b 20b 30b 40b 50b],
        ].freeze

        STOCKMARKET_COLORS = Base::STOCKMARKET_COLORS.merge(
          multiple_buy: :orange,
        ).freeze

        MARKET_TEXT = Base::MARKET_TEXT.merge(
          endgame: 'Game end trigger',
          multiple_buy: 'President can buy 2 shares, move up 2 on sell out',
        ).freeze

        PHASES = [
          {
            name: 'A',
            on: '2T',
            train_limit: 4,
            tiles: [:yellow],
            operating_rounds: 2,
          },
          {
            name: 'B',
            on: '3T',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: 'C',
            on: '2+2',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: 'D',
            on: '3+1',
            train_limit: 3,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
          },
          {
            name: 'E',
            on: '2D+2',
            train_limit: 2,
            tiles: %i[yellow green brown],
            operating_rounds: 3,
          },
          {
            name: 'F',
            on: '4T',
            train_limit: 2,
            tiles: %i[yellow green brown black],
            operating_rounds: 3,
          },
          {
            name: 'G',
            on: '5T',
            train_limit: 2,
            tiles: %i[yellow green brown black gray],
            operating_rounds: 3,
          },
          {
            name: 'H',
            on: '4E',
            train_limit: 2,
            tiles: %i[yellow green brown black gray],
            operating_rounds: 3,
          },
          {
            name: 'I',
            on: '3D+3',
            train_limit: 2,
            tiles: %i[yellow green brown black gray],
            operating_rounds: 3,
          },
        ].freeze

        TRAINS = [
          {
            name: '2T',
            distance: 2,
            price: 80,
            rusts_on: '2+2',
            num: 5,
          },
          {
            name: '3T',
            distance: 3,
            price: 180,
            rusts_on: '2D+2',
            num: 4,
          },
          {
            name: '2+2',
            distance: [{ 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 },
                        { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
            price: 300,
            rusts_on: '4T',
            num: 3,
          },
          {
            name: '3+1',
            distance: [{ 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 },
                        { 'nodes' => %w[city offboard town], 'pay' => 1, 'visit' => 1 }],
            price: 500,
            rusts_on: '3D+3',
            num: 3,
          },
          {
            name: '2D+2',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 2, 'visit' => 2,
                          'multiplier' => 2 },
                        { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
            price: 500,
            rusts_on: '5T',
            num: 2,
          },
          {
            name: '4T',
            distance: 4,
            price: 450,
            rusts_on: '3D+3',
            num: 2,
          },
          {
            name: '5T',
            distance: 5,
            price: 700,
            num: 2,
          },
          {
            name: '4E',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 4, 'visit' => 4 }],
            price: 850,
            num: 2,
          },
          {
            name: '3D+3',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 3, 'visit' => 3,
                          'multiplier' => 2 },
                        { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 }],
            price: 1000,
            num: 20,
          },
        ].freeze

        HOME_TOKEN_TIMING = :operating_round

        SELL_AFTER = :first

        GAME_END_CHECK = { stock_market: :current_or, bankrupt: :immediate }.freeze

        def operating_round(round_num)
          Round::Operating.new(self, [
            Engine::Step::Bankrupt,
            Engine::Step::Track,
            Engine::Step::Token,
            Engine::Step::Route,
            Engine::Step::Dividend,
            Engine::Step::DiscardTrain,
            Engine::Step::BuyTrain,
          ], round_num: round_num)
        end
      end
    end
  end
end
