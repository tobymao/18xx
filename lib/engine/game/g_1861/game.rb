# frozen_string_literal: true

require_relative 'entities'
require_relative 'map'
require_relative 'meta'
require_relative '../g_1867/game'

module Engine
  module Game
    module G1861
      class Game < G1867::Game
        include_meta(G1861::Meta)
        include Entities
        include Map

        CURRENCY_FORMAT_STR = '%s₽'

        PHASES = [
          {
            name: '2',
            train_limit: { minor: 2 },
            tiles: [:yellow],
            operating_rounds: 2,
          },
          {
            name: '3',
            train_limit: { minor: 2, major: 4 },
            tiles: %i[yellow green],
            status: ['can_buy_companies'],
            on: '3',
            operating_rounds: 2,
          },
          {
            name: '4',
            train_limit: { minor: 1, major: 3, national: 99 },
            tiles: %i[yellow green],
            status: %w[can_buy_companies national_operates],
            on: '4',
            operating_rounds: 2,
          },
          {
            name: '5',
            train_limit: { minor: 1, major: 3, national: 99 },
            tiles: %i[yellow green brown],
            status: %w[can_buy_companies national_operates],
            on: '5',
            operating_rounds: 2,
          },
          {
            name: '6',
            train_limit: { minor: 1, major: 2, national: 99 },
            tiles: %i[yellow green brown gray],
            on: '6',
            operating_rounds: 2,
            status: ['national_operates'],
          },
          {
            name: '7',
            train_limit: { minor: 1, major: 2, national: 99 },
            tiles: %i[yellow green brown gray],
            on: '7',
            operating_rounds: 2,
            status: ['national_operates'],
          },
          {
            name: '8',
            train_limit: { major: 2, national: 99 },
            tiles: %i[yellow green brown gray],
            on: '8',
            operating_rounds: 2,
          },
        ].freeze

        TRAINS = [
          {
            name: '2',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 2, 'visit' => 2 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 100,
            rusts_on: '4',
            num: 10,
          },
          {
            name: '3',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 3, 'visit' => 3 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 225,
            rusts_on: '6',
            num: 7,
            events: [{ 'type' => 'green_minors_available' }],
          },
          {
            name: '4',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 4, 'visit' => 4 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 350,
            rusts_on: '8',
            num: 4,
            events: [{ 'type' => 'majors_can_ipo' },
                     { 'type' => 'trainless_nationalization' }],
          },
          {
            name: '5',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 5, 'visit' => 5 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 550,
            num: 4,
            events: [{ 'type' => 'minors_cannot_start' }],
          },
          {
            name: '6',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 6, 'visit' => 6 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 650,
            num: 2,
            events: [{ 'type' => 'nationalize_companies' },
                     { 'type' => 'trainless_nationalization' }],
          },
          {
            name: '7',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 7, 'visit' => 7 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 800,
            num: 2,
          },
          {
            name: '8',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 8, 'visit' => 8 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 1000,
            num: 'unlimited',
            events: [{ 'type' => 'minors_nationalized' },
                     { 'type' => 'trainless_nationalization' }],
          },
          {
            name: '2+2',
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 2, 'visit' => 2 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            multiplier: 2,
            price: 600,
            num: 'unlimited',
            available_on: '8',
          },
          {
            name: '5+5E',
            distance: [{ 'nodes' => ['offboard'], 'pay' => 5, 'visit' => 5 },
                       { 'nodes' => %w[city town], 'pay' => 0, 'visit' => 99 }],
            multiplier: 2,
            price: 1500,
            num: 'unlimited',
            available_on: '8',
          },
        ].freeze

        GAME_END_REASONS_TIMING_TEXT = Base::GAME_END_REASONS_TIMING_TEXT.merge(
          one_more_full_or_set:
            'If the first 8-train is purchased in the first OR of a set the ' \
            'game finishes at the end of the current OR set, otherwise the ' \
            'game ends at the end of the next OR set. In both cases the ' \
            'last OR set is extended to three ORs.',
        ).freeze

        SIX_TRAIN_GAME_END_CHECK = { bank: :current_or, first_six_train: :one_more_full_or_set }.freeze
        SIX_TRAIN_GAME_END_REASON_TEXT =
          'The first 6-train is purchased. Finish the current OR, then play two more ORs with a stock round ' \
          'in the usual sequence'
        SIX_TRAIN_PHASE = 6
        SIX_TRAIN_FINAL_ORS = 2

        GAME_END_REASONS_TEXT = Base::GAME_END_REASONS_TEXT.merge(
          first_six_train: SIX_TRAIN_GAME_END_REASON_TEXT,
        ).freeze
        GAME_END_DESCRIPTION_REASON_MAP_TEXT = Base::GAME_END_DESCRIPTION_REASON_MAP_TEXT.merge(
          first_six_train: 'First 6-train was purchased',
        ).freeze

        STATUS_TEXT = Base::STATUS_TEXT.merge(
          'national_operates' => ['National railway operates',
                                  'After the minors and majors operates the national runs trains, '\
                                  'withholds and buys as many trains as possible'],
        ).freeze
        GREEN_CORPORATIONS = %w[MB Y V TR SV E].freeze

        BONUS_CAPITALS = %w[H8].freeze
        BONUS_REVENUE = 'Q3'
        NATIONAL_RESERVATIONS = %w[E1 H8].freeze

        def rsr_exports_train?
          @optional_rules&.include?(:rsr_exports_train)
        end

        def first_six_train_ends_game?
          @optional_rules&.include?(:first_six_train_ends_game)
        end

        UPGRADE_TARGET_TRAINS = %w[8 2+2 5+5E].freeze
        TRAIN_UPGRADE_DISCOUNT = {
          '5' => 275,
          '6' => 325,
          '7' => 400,
          '8' => 500,
          '2+2' => 300,
          '5+5E' => 750,
        }.freeze

        def game_trains
          return super unless @optional_rules&.include?(:phase_8_train_upgrades)

          super.map do |train|
            UPGRADE_TARGET_TRAINS.include?(train[:name]) ? train.merge(discount: TRAIN_UPGRADE_DISCOUNT) : train
          end
        end

        def game_market
          @optional_rules&.include?(:column_market) ? self.class::COLUMN_MARKET : self.class::GRID_MARKET
        end

        def all_corporations
          corporations + [@national]
        end

        def first_minor
          corporation_by_id('N')
        end

        def unstarted_corporation_summary
          unipoed = (@corporations + @future_corporations).reject(&:ipoed)
          minor = unipoed.select { |c| c.type == :minor }
          major = unipoed.select { |c| c.type == :major }
          ["#{minor.size} minor, #{major.size} major", [@national] + minor + major]
        end

        def init_loans
          @loan_value = 50
          # 16 minors * 2, 8 majors * 5
          # The national can take an infinite (100)
          Array.new(172) { |id| Loan.new(id, @loan_value) }
        end

        def home_token_locations(corporation)
          # Can only place home token in cities that have no other tokens.
          open_locations = hexes.select do |hex|
            hex.tile.cities.any? { |city| city.tokenable?(corporation, free: true) && city.tokens.none? }
          end

          unconnected_hexes(open_locations)
        end

        def place_rsr_home_token
          # RSR on first run places their home token...
          # unless RSR already has a token due to SPW nationalization,
          # in which case the reservation on the other city is removed
          tile = hex_by_id('E1').tile
          return unless @national_reservations.include?(tile.hex.id)
          return if tile.cities.any? { |c| c.tokened_by?(@national) }

          return unless (new_token = @national.next_token)

          @log << "#{@national.name} places a token on #{tile.hex.location_name}"
          @national_reservations.delete(tile.hex.id)
          # St Petersburg slot is the 2nd one
          tile.cities.last.place_token(@national, new_token, check_tokenable: false)
        end

        def nationalization_loan_movement(corporation)
          corporation.loans.each do
            stock_market.move_left(corporation)
          end
        end

        def nationalization_transfer_assets(corporation)
          receiving = []
          companies = transfer(:companies, corporation, @national).map(&:name)
          receiving << "companies (#{companies.join(', ')})" unless companies.empty?

          trains = transfer(:trains, corporation, @national).map(&:name)
          receiving << "trains (#{trains})" unless trains.empty?
          conjunction = receiving.empty? ? '' : 'and '
          receiving << (conjunction + format_currency(corporation.cash)) unless rsr_exports_train?
          corporation.spend(corporation.cash, rsr_exports_train? ? @bank : @national, check_positive: false)
          @log << "#{@national.id} received #{receiving.join(', ')} from #{corporation.id}" unless receiving.empty?
        end

        def maximum_loans(entity)
          entity.type == :national ? 100 : super
        end

        def operating_order
          minors, majors = @corporations.select(&:floated?).sort.partition { |c| c.type == :minor }
          rsr_exports_train? ? minors + majors : minors + majors + [@national]
        end

        def operated_operators
          (@corporations + [@national]).select(&:operated?)
        end

        def add_neutral_tokens
          # 1861 doesn't have neutral tokens
          @green_tokens = []
        end

        def stock_round
          G1867::Round::Stock.new(self, [
            G1867::Step::MajorTrainless,
            Engine::Step::DiscardTrain,
            Engine::Step::HomeToken,
            G1861::Step::BuySellParShares,
          ])
        end

        def operating_round(round_num)
          @national.owner = priority_deal_player
          @log << "#{@national.name} run by #{@national.owner.name}, as they have priority deal"
          calculate_interest
          G1861::Round::Operating.new(self, [
            G1867::Step::MajorTrainless,
            G1861::Step::BuyCompany,
            G1867::Step::RedeemShares,
            G1861::Step::Track,
            G1861::Step::Token,
            G1861::Step::Route,
            G1861::Step::Dividend,
            # The blocking buy company needs to be before loan operations
            [G1861::Step::BuyCompanyPreloan, { blocks: true }],
            G1867::Step::LoanOperations,
            Engine::Step::DiscardTrain,
            G1861::Step::BuyTrain,
            [G1861::Step::BuyCompany, { blocks: true }],
          ], round_num: round_num)
        end

        def or_round_finished
          return unless rsr_exports_train?
          return unless @phase.status.include?('national_operates')

          place_rsr_home_token
          export_train! if final_or_in_set?(@round)
        end

        def export_train!
          depot.export!
          post_train_buy
          game_end_check
        end

        def game_end_check_values
          first_six_train_ends_game? ? SIX_TRAIN_GAME_END_CHECK : super
        end

        def game_end_check_first_six_train?
          @phase.name.to_i >= SIX_TRAIN_PHASE
        end

        def game_end_set_final_turn!(reason, after)
          return unless after == :one_more_full_or_set
          return set_six_train_final_turn! if reason == :first_six_train
          return super unless @round.round_num == 1

          @operating_rounds = @final_operating_rounds = 3
          @final_turn = @turn
        end

        def set_six_train_final_turn!
          return if @final_turn

          operating_rounds_left_in_set = @operating_rounds - @round.round_num
          @final_operating_rounds = SIX_TRAIN_FINAL_ORS - operating_rounds_left_in_set
          @final_turn = @turn + 1
        end
      end
    end
  end
end
