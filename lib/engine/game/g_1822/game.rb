# frozen_string_literal: true

require_relative 'meta'
require_relative 'entities'
require_relative 'map'
require_relative '../base'
require_relative '../stubs_are_restricted'

module Engine
  module Game
    module G1822
      class Game < Game::Base
        include_meta(G1822::Meta)
        include G1822::Entities
        include G1822::Map

        PRIVATE_RED = '#FF7276'
        PRIVATE_GREEN = '#90EE90'
        PRIVATE_BLUE = '#89CFF0'

        BANKRUPTCY_ALLOWED = false

        CURRENCY_FORMAT_STR = '£%s'

        BANK_CASH = 12_000

        CERT_LIMIT = { 2 => 33, 3 => 26, 4 => 20, 5 => 16, 6 => 13, 7 => 11 }.freeze

        EBUY_FROM_OTHERS = :never

        EBUY_CAN_TAKE_PLAYER_LOAN = :after_sell

        STARTING_CASH = { 2 => 900, 3 => 700, 4 => 525, 5 => 420, 6 => 350, 7 => 300 }.freeze

        CAPITALIZATION = :incremental

        MUST_SELL_IN_BLOCKS = false

        TILE_TYPE = :lawson

        TILE_UPGRADES_MUST_USE_MAX_EXITS = %i[cities].freeze

        PLAIN_SYMBOL_UPGRADES = {
          yellow: %w[S T],
        }.freeze

        GAME_END_CHECK = { bank: :full_or, stock_market: :current_or }.freeze
        GAME_END_REASONS_TIMING_TEXT = {
          current_or: 'Next end of an OR',
          full_or: 'Next end of a complete OR set (if bank breaks during an OR). ' \
                   'Next end of an OR (if bank breaks during an SR).',
        }.freeze
        GAME_END_ON_NOTHING_SOLD_IN_SR1 = true
        GAME_END_LOCK_FIRST_TRIGGER = true

        STOCKMARKET_COLORS = Base::STOCKMARKET_COLORS.merge(
          par_1: :red,
          par: :peach,
        ).freeze
        MARKET_TEXT = Base::MARKET_TEXT.merge(
          par_1: 'Par (Majors and Minors, Phases 2-7)',
          par: 'Par (Minors only. Phases 1-7)',
        )
        MARKET = [
          ['', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '550', '600', '650', '700e'],
          ['', '', '', '', '', '', '', '', '', '', '', '', '', '330', '360', '400', '450', '500', '550', '600', '650'],
          ['', '', '', '', '', '', '', '', '', '200', '220', '245', '270', '300', '330', '360', '400', '450', '500',
           '550', '600'],
          %w[70 80 90 100 110 120 135 150 165 180 200 220 245 270 300 330 360 400 450 500 550],
          %w[60 70 80 90 100xp 110 120 135 150 165 180 200 220 245 270 300 330 360 400 450 500],
          %w[50 60 70 80 90xp 100 110 120 135 150 165 180 200 220 245 270 300 330],
          %w[45y 50 60 70 80xp 90 100 110 120 135 150 165 180 200 220 245],
          %w[40y 45y 50 60 70xp 80 90 100 110 120 135 150 165 180],
          %w[35y 40y 45y 50 60xp 70 80 90 100 110 120 135],
          %w[30y 35y 40y 45y 50p 60 70 80 90 100],
          %w[25y 30y 35y 40y 45y 50 60 70 80],
          %w[20y 25y 30y 35y 40y 45y 50y 60y],
          %w[15y 20y 25y 30y 35y 40y 45y],
          %w[10y 15y 20y 25y 30y 35y],
          %w[5y 10y 15y 20y 25y],
        ].freeze

        PHASES = [
          {
            name: '1',
            on: '',
            train_limit: { minor: 2, major: 4 },
            tiles: [:yellow],
            status: ['minor_float_phase1'],
            operating_rounds: 1,
          },
          {
            name: '2',
            on: %w[2 3],
            train_limit: { minor: 2, major: 4 },
            tiles: [:yellow],
            status: %w[can_convert_concessions minor_float_phase2],
            operating_rounds: 2,
          },
          {
            name: '3',
            on: '3',
            train_limit: { minor: 2, major: 4 },
            tiles: %i[yellow green],
            status: %w[can_buy_trains can_convert_concessions minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '4',
            on: '4',
            train_limit: { minor: 1, major: 3 },
            tiles: %i[yellow green],
            status: %w[can_buy_trains can_convert_concessions minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '5',
            on: '5',
            train_limit: { minor: 1, major: 2 },
            tiles: %i[yellow green brown],
            status: %w[can_buy_trains
                       can_acquire_minor_bidbox
                       can_par
                       minors_green_upgrade
                       minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '6',
            on: '6',
            train_limit: { minor: 1, major: 2 },
            tiles: %i[yellow green brown],
            status: %w[can_buy_trains
                       can_acquire_minor_bidbox
                       can_par
                       full_capitalisation
                       minors_green_upgrade
                       minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '7',
            on: '7',
            train_limit: { minor: 1, major: 2 },
            tiles: %i[yellow green brown gray],
            status: %w[can_buy_trains
                       can_acquire_minor_bidbox
                       can_par
                       full_capitalisation
                       minors_green_upgrade
                       minor_float_phase3on],
            operating_rounds: 2,
          },
        ].freeze

        TRAINS = [
          {
            name: 'L',
            distance: [
              {
                'nodes' => ['city'],
                'pay' => 1,
                'visit' => 1,
              },
              {
                'nodes' => ['town'],
                'pay' => 1,
                'visit' => 1,
              },
            ],
            num: 22,
            price: 60,
            rusts_on: '3',
            variants: [
              {
                name: '2',
                distance: 2,
                price: 120,
                rusts_on: '4',
                available_on: '1',
              },
            ],
          },
          {
            name: '3',
            distance: 3,
            num: 9,
            price: 200,
            rusts_on: '6',
          },
          {
            name: '4',
            distance: 4,
            num: 6,
            price: 300,
            rusts_on: '7',
          },
          {
            name: '5',
            distance: 5,
            num: 3,
            price: 500,
            events: [
              {
                'type' => 'close_concessions',
              },
            ],
          },
          {
            name: '6',
            distance: 6,
            num: 3,
            price: 600,
            events: [
              {
                'type' => 'full_capitalisation',
              },
            ],
          },
          {
            name: '7',
            distance: 7,
            num: 'unlimited',
            price: 750,
            variants: [
              {
                name: 'E',
                distance: 99,
                multiplier: 2,
                price: 1000,
              },
            ],
            events: [
              {
                'type' => 'phase_revenue',
              },
            ],
          },
          {
            name: '2P',
            extra: true,
            distance: 2,
            num: 2,
            price: 0,
          },
          {
            name: 'LP',
            extra: true,
            distance: [
              {
                'nodes' => ['city'],
                'pay' => 1,
                'visit' => 1,
              },
              {
                'nodes' => ['town'],
                'pay' => 1,
                'visit' => 1,
              },
            ],
            num: 1,
            price: 0,
          },
          {
            name: '5P',
            distance: 5,
            num: 1,
            price: 500,
          },
          {
            name: 'P+',
            extra: true,
            distance: [
              {
                'nodes' => ['city'],
                'pay' => 99,
                'visit' => 99,
              },
              {
                'nodes' => ['town'],
                'pay' => 99,
                'visit' => 99,
              },
            ],
            num: 2,
            price: 0,
          },
        ].freeze

        TRAIN_AUTOROUTE_GROUPS = [
          %w[E],
        ].freeze

        LAYOUT = :flat

        SELL_MOVEMENT = :down_share

        HOME_TOKEN_TIMING = :operate
        MUST_BID_INCREMENT_MULTIPLE = true
        MUST_BUY_TRAIN = :always
        NEXT_SR_PLAYER_ORDER = :most_cash

        SELL_AFTER = :full_or_turn

        SELL_BUY_ORDER = :sell_buy

        EVENTS_TEXT = {
          'close_concessions' =>
            ['Concessions close', 'All concessions close without compensation, major companies float at 50%'],
          'full_capitalisation' =>
            ['Full capitalisation', 'Major companies receive full capitalisation when floated'],
          'phase_revenue' =>
            ['Phase revenue companies close', 'P15-HR and P20-C&WR close if not owned by a major company'],
        }.freeze

        STATUS_TEXT = Base::STATUS_TEXT.merge(
          'can_buy_trains' => ['Buy trains', 'Can buy trains from other corporations'],
          'can_convert_concessions' => ['Convert concessions',
                                        'Can float a major company by converting a concession'],
          'can_acquire_minor_bidbox' => ['Acquire a minor from bidbox',
                                         'Can acquire a minor from bidbox for £200, must have connection '\
                                         'to start location'],
          'can_par' => ['Majors 50% float', 'Majors companies require 50% sold to float'],
          'full_capitalisation' => ['Full capitalisation', 'Majors receives full capitalisation '\
                                                           '(the remaining five shares are placed in the bank)'],
          'minor_float_phase1' => ['Minors receive £100 in capital', 'Minors receive 100 capital with 50 stock value'],
          'minor_float_phase2' => ['Minors receive 2X stock value in capital',
                                   'Minors receive 2X stock value as capital '\
                                   'and float at between 50 to 100 stock value based on bid'],
          'minor_float_phase3on' => ['Minors receive winning bid as capital',
                                     'Minors receive entire winning bid as capital '\
                                     'and float at between 50 to 100 stock value based on bid'],
          'l_upgrade' => ['£70 L-train upgrades',
                          'The cost to upgrade an L-train to a 2-train is reduced from £80 to £70.'],
        ).freeze

        BIDDING_BOX_MINOR_COUNT = 4
        BIDDING_BOX_CONCESSION_COUNT = 3
        BIDDING_BOX_PRIVATE_COUNT = 3

        BIDDING_BOX_MINOR_COLOR = '#c6e9af'

        BIDDING_BOX_START_MINOR = 'M24'
        BIDDING_BOX_START_CONCESSION = 'C1'
        BIDDING_BOX_START_PRIVATE = 'P1'

        TWO_HOME_CORPORATION = 'LNWR'

        BIDDING_TOKENS = {
          '2' => 8,
          '3' => 6,
          '4' => 5,
          '5' => 4,
          '6' => 3,
          '7' => 3,
        }.freeze

        BIDDING_TOKENS_PER_ACTION = 3

        COMPANY_CONCESSION_PREFIX = 'C'
        COMPANY_MINOR_PREFIX = 'M'
        COMPANY_PRIVATE_PREFIX = 'P'

        EXCHANGE_TOKENS = {
          'LNWR' => 4,
          'GWR' => 3,
          'LBSCR' => 3,
          'SECR' => 3,
          'CR' => 3,
          'MR' => 3,
          'LYR' => 3,
          'NBR' => 3,
          'SWR' => 3,
          'NER' => 3,
        }.freeze

        EXTRA_TRAIN_PULLMAN = 'P+'
        EXTRA_TRAIN_PERMANENTS = %w[2P LP].freeze
        LOCAL_TRAINS = %w[L LP].freeze
        E_TRAIN = 'E'

        # see https://github.com/tobymao/18xx/issues/8479#issuecomment-1336324812
        LOCAL_TRAIN_CAN_CARRY_MAIL = false

        LIMIT_TOKENS_AFTER_MERGER = 9

        DOUBLE_HEX = %w[D35 F7 H21 H37].freeze
        CARDIFF_HEX = 'F35'
        LONDON_HEX = 'M38'
        ENGLISH_CHANNEL_HEX = 'P43'
        FRANCE_HEX = 'Q44'

        COMPANY_MTONR = 'P2'
        COMPANY_LCDR = 'P5'
        COMPANY_EGR = 'P8'
        COMPANY_DOUBLE_CASH = 'P9'
        COMPANY_DOUBLE_CASH_REVENUE = [0, 0, 0, 20, 20, 40, 40, 60].freeze
        COMPANY_GSWR = 'P10'
        COMPANY_GSWR_DISCOUNT = 40
        COMPANY_BER = 'P11'
        COMPANY_LSR = 'P12'
        COMPANY_10X_REVENUE = 'P15'
        COMPANY_OSTH = 'P16'
        COMPANY_LUR = 'P17'
        COMPANY_CHPR = 'P18'
        COMPANY_5X_REVENUE = 'P20'
        COMPANY_HSBC = 'P21'
        COMPANY_HSBC_TILE_LAYS = [
          { lay: true, upgrade: true },
          { lay: true, upgrade: :not_if_upgraded, cannot_reuse_same_hex: true },
        ].freeze
        COMPANY_HSBC_TILES = %w[N21 N23].freeze

        COMPANY_SHORT_NAMES = {
          'P1' => 'P1 (5-Train)',
          'P2' => 'P2 (Remove Town)',
          'P3' => 'P3 (Permanent 2T)',
          'P4' => 'P4 (Permanent 2T)',
          'P5' => 'P5 (English Channel)',
          'P6' => 'P6 (Mail Contract)',
          'P7' => 'P7 (Mail Contract)',
          'P8' => 'P8 (Hill Discount)',
          'P9' => 'P9 (Double Cash)',
          'P10' => 'P10 (River Discount)',
          'P11' => 'P11 (Adv. Tile Lay)',
          'P12' => 'P12 (Extra Tile Lay)',
          'P13' => 'P13 (Pullman)',
          'P14' => 'P14 (Pullman)',
          'P15' => 'P15 (£10x Phase)',
          'P16' => 'P16 (Tax Haven)',
          'P17' => 'P17 (Move Card)',
          'P18' => 'P18 (Station Swap)',
          'P19' => 'P19 (Perm. L Train)',
          'P20' => 'P20 (£5x Phase)',
          'P21' => 'P21 (Grimsby/Hull Bridge)',
          'C1' => 'LNWR',
          'C2' => 'GWR',
          'C3' => 'LBSCR',
          'C4' => 'SECR',
          'C5' => 'CR',
          'C6' => 'MR',
          'C7' => 'LYR',
          'C8' => 'NBR',
          'C9' => 'SWR',
          'C10' => 'NER',
          'M1' => '1',
          'M2' => '2',
          'M3' => '3',
          'M4' => '4',
          'M5' => '5',
          'M6' => '6',
          'M7' => '7',
          'M8' => '8',
          'M9' => '9',
          'M10' => '10',
          'M11' => '11',
          'M12' => '12',
          'M13' => '13',
          'M14' => '14',
          'M15' => '15',
          'M16' => '16',
          'M17' => '17',
          'M18' => '18',
          'M19' => '19',
          'M20' => '20',
          'M21' => '21',
          'M22' => '22',
          'M23' => '23',
          'M24' => '24',
          'M25' => '25',
          'M26' => '26',
          'M27' => '27',
          'M28' => '28',
          'M29' => '29',
          'M30' => '30',
        }.freeze

        MAJOR_TILE_LAYS = [{ lay: true, upgrade: true }, { lay: :not_if_upgraded, upgrade: false }].freeze

        MERTHYR_TYDFIL_PONTYPOOL_HEX = 'F33'

        MINOR_START_PAR_PRICE = 50
        MINOR_BIDBOX_PRICE = 200
        MINOR_GREEN_UPGRADE = %w[yellow green].freeze

        MINOR_14_ID = '14'
        MINOR_14_HOME_HEX = 'M38'
        PENDING_HOME_TOKENERS = [MINOR_14_ID].freeze

        PLUS_EXPANSION_BIDBOX_1 = %w[P1 P3 P4 P13 P14 P19].freeze
        PLUS_EXPANSION_BIDBOX_2 = %w[P2 P5 P8 P10 P11 P12 P21].freeze
        PLUS_EXPANSION_BIDBOX_3 = %w[P6 P7 P9 P15 P16 P17 P18 P20].freeze

        PRIVATE_COMPANIES_ACQUISITION = {
          'P1' => { acquire: %i[major], phase: 5 },
          'P2' => { acquire: %i[major minor], phase: 2 },
          'P3' => { acquire: %i[major], phase: 2 },
          'P4' => { acquire: %i[major], phase: 2 },
          'P5' => { acquire: %i[major], phase: 3 },
          'P6' => { acquire: %i[major], phase: 3 },
          'P7' => { acquire: %i[major], phase: 3 },
          'P8' => { acquire: %i[major minor], phase: 3 },
          'P9' => { acquire: %i[major minor], phase: 3 },
          'P10' => { acquire: %i[major minor], phase: 3 },
          'P11' => { acquire: %i[major minor], phase: 2 },
          'P12' => { acquire: %i[major minor], phase: 3 },
          'P13' => { acquire: %i[major minor], phase: 5 },
          'P14' => { acquire: %i[major minor], phase: 5 },
          'P15' => { acquire: %i[major minor], phase: 2 },
          'P16' => { acquire: %i[none], phase: 0 },
          'P17' => { acquire: %i[major], phase: 2 },
          'P18' => { acquire: %i[major], phase: 5 },
          'P19' => { acquire: %i[major minor], phase: 1 },
          'P20' => { acquire: %i[major minor], phase: 3 },
          'P21' => { acquire: %i[major minor], phase: 2 },
        }.freeze

        PRIVATE_MAIL_CONTRACTS = %w[P6 P7].freeze
        PRIVATE_REMOVE_REVENUE = %w[P5 P6 P7 P8 P10 P17 P18 P21].freeze
        PRIVATE_PHASE_REVENUE = %w[P15 P20].freeze
        PRIVATE_TRAINS = %w[P1 P3 P4 P13 P14 P19].freeze

        STARTING_COMPANIES = %w[P1 P2 P3 P4 P5 P6 P7 P8 P9 P10 P11 P12 P13 P14 P15 P16 P17 P18
                                C1 C2 C3 C4 C5 C6 C7 C8 C9 C10 M1 M2 M3 M4 M5 M6 M7 M8 M9 M10 M11 M12 M13 M14 M15
                                M16 16 M17 M18 M19 M20 M21 M22 M23 M24].freeze
        STARTING_COMPANIES_PLUS = %w[P1 P2 P3 P4 P5 P6 P7 P8 P9 P10 P11 P12 P13 P14 P15 P16 P17 P18 P19 P20 P21
                                     C1 C2 C3 C4 C5 C6 C7 C8 C9 C10 M1 M2 M3 M4 M5 M6 M7 M8 M9 M10 M11 M12 M13 M14 M15
                                     M16 16 M17 M18 M19 M20 M21 M22 M23 M24 M25 M26 M27 M28 M29 M30].freeze

        STARTING_CORPORATIONS = %w[1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24
                                   LNWR GWR LBSCR SECR CR MR LYR NBR SWR NER].freeze
        STARTING_CORPORATIONS_PLUS = %w[1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29
                                        30 LNWR GWR LBSCR SECR CR MR LYR NBR SWR NER].freeze

        # can the tax haven private own multiple shares?
        TAX_HAVEN_MULTIPLE = false

        TOKEN_PRICE = 100

        TRACK_PLAIN = %w[7 8 9 80 81 82 83 544 545 546 60 169].freeze
        TRACK_TOWN = %w[3 4 58 141 142 143 144 767 768 769 X17].freeze

        UPGRADEABLE_S_YELLOW_CITY_TILE = '57'
        UPGRADEABLE_S_YELLOW_ROTATIONS = [2, 5].freeze
        UPGRADEABLE_S_HEX_NAME = 'D35'

        UPGRADE_COST_L_TO_2 = 80
        UPGRADE_COST_L_TO_2_PHASE_2 = 80

        attr_reader :minor_14_city_exit, :tax_haven
        attr_accessor :bidding_token_per_player

        def bank_sort(corporations)
          corporations.reject { |c| c.type == :minor }.sort_by(&:name)
        end

        def can_par?(corporation, parrer)
          return false if corporation.type == :minor ||
            !(@phase.status.include?('can_convert_concessions') || @phase.status.include?('can_par'))

          super
        end

        def can_run_route?(entity)
          entity.trains.any? { |t| self.class::LOCAL_TRAINS.include?(t.name) } || super
        end

        def check_distance(route, visits, train = nil)
          train ||= route.train
          raise GameError, 'Cannot run Pullman train' if pullman_train?(train)

          if (english_channel_visits = english_channel_visit(visits)).positive?
            if self.class::LOCAL_TRAINS.include?(train.name)
              raise GameError, 'LP train cannot have a route over the English Channel'
            end

            # 8.1.4 Must visit both hex tiles to be a valid visit. If you are
            # tokened out from France then you can't visit the English Channel
            # tile either.
            raise RouteTooShort, 'Must connect English Channel to France' if english_channel_visits == 1

            if english_channel_visits == 2 && visits.size == 2
              raise GameError, 'Route must have at least 2 stops; English Channel to France only counts as 1'
            end
          end

          if train_type(train) == :etrain
            tokened_city = ->(visit) { visit.city? && visit.tokened_by?(route.corporation, types: %i[normal destination]) }

            tokens_visited = visits.count(&tokened_city)
            raise GameError, 'E-train route must have at least 2 tokened cities' if tokens_visited < 2

            etrain_valid_start_end =
              case [visits.first, visits.last].count(&tokened_city)
              when 2
                true
              when 1
                english_channel_etrain?(route.corporation, english_channel_visits)
              else
                false
              end
            unless etrain_valid_start_end
              tokens_placed = route.corporation.tokens.count { |t| t.used && %i[normal destination].include?(t.type) }
              raise RouteTooLong, 'E-train route cannot extend beyond tokened cities' if tokens_visited == tokens_placed

              raise GameError, 'E-train route must start and end at tokened cities'
            end
          end

          super
        end

        def check_overlap(routes)
          # Tracks by e-train and normal trains
          tracks_by_type = Hash.new { |h, k| h[k] = [] }

          # Merthyr Tydfil and Pontypool
          merthyr_tydfil_pontypool = {}

          routes.each do |route|
            route.paths.each do |path|
              a = path.a
              b = path.b

              tracks = tracks_by_type[train_type(route.train)]
              tracks << [path.hex, a.num, path.lanes[0][1]] if a.edge?
              tracks << [path.hex, b.num, path.lanes[1][1]] if b.edge?

              if b.edge? && a.town? && (nedge = a.tile.preferred_city_town_edges[a]) && nedge != b.num
                tracks << [path.hex, a, path.lanes[0][1]]
              end
              if a.edge? && b.town? && (nedge = b.tile.preferred_city_town_edges[b]) && nedge != a.num
                tracks << [path.hex, b, path.lanes[1][1]]
              end

              if path.hex.id == self.class::MERTHYR_TYDFIL_PONTYPOOL_HEX
                merthyr_tydfil_pontypool[a.num] = true if a.edge?
                merthyr_tydfil_pontypool[b.num] = true if b.edge?
              end
            end
          end

          tracks_by_type.each do |_type, tracks|
            tracks.group_by(&:itself).each do |k, v|
              raise GameError, "Route can't reuse track on #{k[0].id}" if v.size > 1
            end
          end

          check_local_cities(routes)

          # Check Merthyr Tydfil and Pontypool, only one of the 2 tracks may be used
          return if !merthyr_tydfil_pontypool[1] || !merthyr_tydfil_pontypool[2]

          raise GameError, 'May only use one of the tracks connecting Merthyr Tydfil and Pontypool'
        end

        # Check local train not use the same token more then one time
        def check_local_cities(routes)
          local_cities = []
          routes.each do |route|
            local_cities.concat(route.visited_stops.select(&:city?)) if route.train.local? && !route.chains.empty?
          end

          local_cities.group_by(&:itself).each do |k, v|
            raise GameError, "Local train can only use each token on #{k.hex.id} once" if v.size > 1
          end
        end

        # called by AutoRouter
        def check_other(route)
          check_local_cities(route.routes)
          check_merthyr_tydfil_pontypool(route)
        end

        def check_merthyr_tydfil_pontypool(route)
          terminus = merthyr_tydfil_pontypool_terminus(route)
          return if !terminus || route.visited_stops.size <= 2

          tokened_stops = route.visited_stops.select { |stop| stop.tokened_by?(route.corporation) }
          return unless tokened_stops == [terminus]

          raise GameError, 'Route cannot continue beyond Merthyr Tydfil or Pontypool'
        end

        def merthyr_tydfil_pontypool_terminus(route)
          paths = route.ordered_paths
          merthyr_tydfil_pontypool_terminus_on(paths.first) || merthyr_tydfil_pontypool_terminus_on(paths.last)
        end

        def merthyr_tydfil_pontypool_terminus_on(path)
          path.nodes.first if path&.ignore?
        end

        def company_bought(company, entity)
          # On acquired abilities
          on_acquired_train(company, entity) if self.class::PRIVATE_TRAINS.include?(company.id)
          on_acquired_remove_revenue(company) if self.class::PRIVATE_REMOVE_REVENUE.include?(company.id)
          on_acquired_phase_revenue(company) if self.class::PRIVATE_PHASE_REVENUE.include?(company.id)
          on_acquired_double_cash(company) if company.id == self.class::COMPANY_DOUBLE_CASH
        end

        def company_status_str(company)
          bidbox_status_str(company) ||
            company_status_game_specific(company) ||
            nil
        end

        def bidbox_status_str(company)
          index = bidbox_minors.index(company) ||
                  bidbox_concessions.index(company) ||
                  bidbox_privates.index(company)
          return unless index

          status = ["Bid box #{index + 1}"]
          status.concat(minor_float_status(company))
          status
        end

        def company_status_game_specific(company)
          return unless company.company?

          if self.class::PRIVATE_PHASE_REVENUE.include?(company.sym) && company.owner&.player?
            return "(#{format_currency(@phase_revenue[company.sym].cash)})"
          end

          if company.sym == self.class::COMPANY_OSTH && company.owner&.player? && player_value(@tax_haven).positive?
            cash = format_currency(@tax_haven.cash)
            shares = @tax_haven.shares.map { |s| s.corporation.name }.join(',')
            return "(#{cash},#{shares})"
          end

          nil
        end

        def minor_float_status(company)
          return [] unless company.company?
          return [] unless company.sym[0] == self.class::COMPANY_MINOR_PREFIX
          return [minor_float_status_train_export(company)] unless (bid = @round.highest_bid(company))

          float_index = minor_float_index(company)
          status = ["Float Order: #{float_index + 1}"]

          share_price = minor_float_share_price(bid)
          presidency_price = share_price.price * 2
          status << "Share Price: #{format_currency(share_price.price)}"

          cash = minor_float_starting_cash(bid.price, presidency_price)
          status << "Starting Cash: #{format_currency(cash)}"

          status
        end

        def minors_to_float
          to_float = bidbox_minors.filter_map.with_index do |minor, bb_index|
            next unless (minor_bid = @round.highest_bid(minor))

            [minor_bid, bb_index]
          end
          to_float.sort_by { |mb, bb_index| [mb.price, -bb_index] }.reverse
        end

        def minor_float_index(company)
          minors_to_float.find_index { |mb, _bb_idx| mb.company == company }
        end

        def minor_float_share_price(bid)
          bid_amount = bid.price

          max_par_price = stock_market.par_prices.map(&:price).max
          par_price_to_find = phase.name.to_i == 1 ? self.class::MINOR_START_PAR_PRICE : bid_amount / 2
          par_price_to_find = max_par_price if par_price_to_find > max_par_price

          stock_market.par_prices.find { |pp| pp.price <= par_price_to_find }
        end

        def minor_float_starting_cash(bid_amount, presidency_price)
          if phase.name.to_i < 3
            presidency_price
          else
            bid_amount
          end
        end

        def minor_float_status_train_export(company)
          return unless company.company?
          return if @round.highest_bid(company)

          upcoming_l_count = depot.upcoming.count { |t| t.name == 'L' }
          bidless_minors = bidbox_minors.reject { |m| @round.highest_bid(m) }

          will_remove_l = (bidless_minors.index(company) + 1) <= upcoming_l_count

          l_2 = 'L/2'

          to_export =
            if company == bidbox_minors.first
              train = depot.upcoming[upcoming_l_count.positive? ? bidless_minors.size : 0]
              if train.name == 'L'
                "two #{l_2} trains"
              elsif will_remove_l
                "#{l_2} train and 3 train"
              else
                "#{train.name} train"
              end
            elsif will_remove_l
              "#{l_2} train"
            end

          "no bids: will #{minor_float_train_export_verb} #{to_export}" if to_export
        end

        def minor_float_train_export_verb
          'remove'
        end

        def compute_other_paths(routes, route)
          routes.flat_map do |r|
            next if r == route || train_type(route.train) != train_type(r.train)

            r.paths
          end
        end

        def crowded_corps
          @crowded_corps ||= corporations.select { |c| crowded_corp?(c) }
        end

        def crowded_corp?(corp)
          crowded = num_corp_trains(corp) > train_limit(corp)
          crowded |= extra_train_permanent_count(corp) > 1
          crowded |= pullman_train_count(corp) > 1
          crowded
        end

        def discountable_trains_for(corporation)
          discount_info = super

          upgrade_cost = if @phase.name.to_i < 2
                           self.class::UPGRADE_COST_L_TO_2
                         else
                           self.class::UPGRADE_COST_L_TO_2_PHASE_2
                         end
          corporation.trains.select { |t| t.name == 'L' }.each do |train|
            discount_info << [train, train, '2', upgrade_cost]
          end
          discount_info
        end

        def tax_haven_value(player)
          company = company_by_id(self.class::COMPANY_OSTH)

          return 0 unless company
          return 0 if company.owner != player

          [player_value(@tax_haven), 0].max
        end

        def company_value(company)
          company.id == self.class::COMPANY_OSTH ? player_value(@tax_haven) : company.value
        end

        def entity_can_use_company?(entity, company)
          entity == company.owner
        end

        def event_close_concessions!
          @log << '-- Event: Concessions close --'
          @companies.select { |c| c.id[0] == self.class::COMPANY_CONCESSION_PREFIX && !c.closed? }.each(&:close!)
          @corporations.select { |c| !c.floated? && c.type == :major }.each do |corporation|
            corporation.par_via_exchange = nil
            corporation.float_percent = 50
          end
        end

        def event_full_capitalisation!
          @log << '-- Event: Major companies receive full capitalisation when floated --'
          @corporations.select { |c| !c.floated? && c.type == :major }.each do |corporation|
            corporation.capitalization = :full
          end
        end

        def event_phase_revenue!
          @log << '-- Event: Phase revenue companies close with money returned to the bank --'
          self.class::PRIVATE_PHASE_REVENUE.each do |company_id|
            company = @companies.find { |c| c.id == company_id }
            next if !company || company&.closed? || !@phase_revenue[company_id]

            @log << "#{company.name} closes"
            @phase_revenue[company.id].spend(@phase_revenue[company.id].cash, @bank) if @phase_revenue[company.id].cash.positive?
            @phase_revenue[company.id] = nil
            company.close!
          end
        end

        def float_corporation(corporation)
          if @phase.status.include?('full_capitalisation') && corporation.type == :major
            # Transfer any money corporation have gotten during phase 5 with incremental floating
            corporation.spend(corporation.cash, @bank) if corporation.cash.positive?

            bundle = ShareBundle.new(corporation.shares_of(corporation))
            @share_pool.transfer_shares(bundle, @share_pool)
            @log << "#{corporation.name}'s remaining shares are transferred to the Market"
          end

          super

          # Make sure after its floated its incremental.
          corporation.capitalization = :incremental if corporation.type == :major
        end

        def home_token_locations(corporation)
          [hex_by_id(self.class::MINOR_14_HOME_HEX)] if corporation.id == self.class::MINOR_14_ID
        end

        def ipo_name(_entity = nil)
          'Treasury'
        end

        def issuable_shares(entity)
          return [] if !entity.corporation? || (entity.corporation? && entity.type != :major)
          return [] if entity.num_ipo_shares.zero? || entity.operating_history.size < 2

          bundles_for_corporation(entity, entity)
            .select { |bundle| @share_pool.fit_in_bank?(bundle) }
            .map { |bundle| reduced_bundle_price_for_market_drop(bundle) }
        end

        def choose_step
          [G1822::Step::Choose]
        end

        def next_round!
          @round =
            case @round
            when G1822::Round::Choices
              @operating_rounds = @phase.operating_rounds
              reorder_players
              new_operating_round
            when Engine::Round::Stock
              G1822::Round::Choices.new(self, choose_step, round_num: @round.round_num)
            when Engine::Round::Operating
              if @round.round_num < @operating_rounds
                or_round_finished
                new_operating_round(@round.round_num + 1)
              else
                @turn += 1
                or_round_finished
                or_set_finished
                new_stock_round
              end
            when init_round.class
              init_round_finished
              reorder_players
              new_stock_round
            end
        end

        def num_certs(entity)
          super + num_certs_modification(entity)
        end

        def num_certs_modification(entity)
          entity.companies.find { |c| c.id == self.class::COMPANY_OSTH } ? -1 : 0
        end

        def tile_lays(entity)
          return self.class::COMPANY_HSBC_TILE_LAYS if entity.id == self.class::COMPANY_HSBC

          operator = entity.company? ? entity.owner : entity
          return self.class::MAJOR_TILE_LAYS if @phase.name.to_i >= 3 && operator.corporation? && operator.type == :major

          super
        end

        def train_help(_entity, runnable_trains, _routes)
          return [] if runnable_trains.empty?

          entity = runnable_trains.first.owner

          # L - trains
          l_trains = runnable_trains.any? { |t| self.class::LOCAL_TRAINS.include?(t.name) }

          # Destination bonues
          destination_token = nil
          destination_token = entity.tokens.find { |t| t.used && t.type == :destination } if entity.type == :major

          # Mail contract
          mail_contracts = entity.companies.any? { |c| self.class::PRIVATE_MAIL_CONTRACTS.include?(c.id) }

          help = []
          if l_trains
            help << "L (local) trains run in a city which has a #{entity.name} token. "\
                    'They can additionally run to a single small station, but are not required to do so. '\
                    'They can thus be considered 1 (+1) trains. '\
                    'Only one L train may operate on each station token.'
          end

          if destination_token
            help << 'When a train runs between its home station token and its destination station token it doubles '\
                    'the value of its destination station. This only applies to one train per operating turn.'
          end

          help << train_help_mail_contracts if mail_contracts

          help
        end

        def train_help_mail_contracts
          'Mail contract(s) gives a subsidy equal to one half of the base value of the start and end '\
            'stations from one of the trains operated. Doubled values (for E trains or destination tokens) '\
            'do not count. L-trains cannot use mail contracts.'
        end

        def init_companies(players)
          game_companies.map do |company|
            next if players.size < (company[:min_players] || 0)
            next unless starting_companies.include?(company[:sym])

            company = init_private_company_color(company)
            Company.new(**company)
          end.compact
        end

        def init_private_company_color(company)
          return company unless company[:sym][0] == self.class::COMPANY_PRIVATE_PREFIX

          company[:color] =
            if company[:desc].start_with?('MAJOR/MINOR,')
              self.class::PRIVATE_GREEN
            elsif company[:desc].start_with?('MAJOR,')
              self.class::PRIVATE_RED
            elsif company[:desc].start_with?('CANNOT BE ACQUIRED.')
              self.class::PRIVATE_BLUE
            end

          company
        end

        def init_company_abilities
          @companies.each do |company|
            next unless (ability = abilities(company, :exchange))
            next unless ability.from.include?(:par)

            exchange_corporations(ability).first.par_via_exchange = company
          end

          super
        end

        def init_corporations(stock_market)
          # Make sure we have the correct starting corporations
          starting_corporations = if optional_plus_expansion?
                                    self.class::STARTING_CORPORATIONS_PLUS
                                  else
                                    self.class::STARTING_CORPORATIONS
                                  end
          game_corporations.map do |corporation|
            next unless starting_corporations.include?(corporation[:sym])

            Corporation.new(
              min_price: stock_market.par_prices.map(&:price).min,
              capitalization: self.class::CAPITALIZATION,
              **corporation.merge(corporation_opts),
            )
          end.compact
        end

        def init_round
          stock_round
        end

        def init_stock_market
          G1822::StockMarket.new(game_market, self.class::CERT_LIMIT_TYPES,
                                 multiple_buy_types: self.class::MULTIPLE_BUY_TYPES)
        end

        def company_header(company)
          case company.id[0]
          when self.class::COMPANY_MINOR_PREFIX
            'MINOR RAILWAY'
          when self.class::COMPANY_CONCESSION_PREFIX
            'CONCESSION'
          else
            super
          end
        end

        # TODO: [1822] Make include with 1861, 1867
        def operating_order
          minors, majors = @corporations.select(&:floated?).sort.partition { |c| c.type == :minor }
          minors + majors
        end

        def operating_round(round_num)
          Engine::Round::Operating.new(self, [
            G1822::Step::DiscardTrain,
            G1822::Step::PendingToken,
            G1822::Step::FirstTurnHousekeeping,
            G1822::Step::AcquireCompany,
            G1822::Step::SpecialChoose,
            G1822::Step::SpecialTrack,
            G1822::Step::SpecialToken,
            G1822::Step::Track,
            G1822::Step::DestinationToken,
            G1822::Step::Token,
            G1822::Step::Route,
            G1822::Step::Dividend,
            G1822::Step::BuyTrain,
            G1822::Step::MinorAcquisition,
            G1822::Step::PendingToken,
            G1822::Step::IssueShares,
          ], round_num: round_num)
        end

        def payout_companies
          set_private_revenues
          super
        end

        def set_private_revenues
          # Set the correct revenue of P15-HR, P20-C&WR and P9-M&GNR
          @companies.each do |c|
            next unless c.owner

            if self.class::PRIVATE_PHASE_REVENUE.include?(c.id)
              multiplier = case c.id
                           when self.class::COMPANY_10X_REVENUE
                             10
                           when self.class::COMPANY_5X_REVENUE
                             5
                           end
              revenue = @phase.name.to_i * multiplier
              c.revenue = revenue
              @bank.spend(revenue, @phase_revenue[c.id])
              @log << "#{c.name} collects #{format_currency(revenue)}"
            end

            if c.id == self.class::COMPANY_DOUBLE_CASH && c.owner.corporation?
              c.revenue = self.class::COMPANY_DOUBLE_CASH_REVENUE[@phase.name.to_i]
            end
          end
        end

        def place_home_token(corporation)
          return if corporation.tokens.first&.used

          super

          # Special for LNWR, it gets its destination token. But wont get the bonus until home
          # and destination is connected
          return unless corporation.id == self.class::TWO_HOME_CORPORATION

          hex = hex_by_id(corporation.destination_coordinates)
          token = corporation.find_token_by_type(:destination)
          place_destination_token(corporation, hex, token)
        end

        def player_value(player)
          super + tax_haven_value(player)
        end

        def purchasable_companies(entity = nil)
          return [] unless entity

          @companies.select do |company|
            company.owner&.player? && entity != company.owner && !company.closed? && !abilities(company, :no_buy) &&
              acquire_private_company?(entity, company)
          end
        end

        def redeemable_shares(entity)
          return [] if !entity.corporation? || (entity.corporation? && entity.type != :major)

          bundles_for_corporation(@share_pool, entity).reject { |bundle| entity.cash < bundle.price }
        end

        def reorder_players(_order = nil)
          current_order = @players.dup.reverse
          @players.sort_by! do |p|
            cash = p.cash
            cash *= 2 if @double_cash_choice == p
            [cash, current_order.index(p)]
          end.reverse!

          player_order = @players.map do |p|
            double = ' doubled' if @double_cash_choice == p
            "#{p.name} (#{format_currency(p.cash)}#{double})"
          end.join(', ')

          @log << "-- New player order: #{player_order}"

          # Reset the choice for P9-M&GNR
          @double_cash_choice = nil
        end

        def revenue_for(route, stops)
          if route.hexes.size != route.hexes.uniq.size &&
              route.hexes.none? { |h| self.class::DOUBLE_HEX.include?(h.name) }
            raise GameError, 'Route visits same hex twice'
          end

          revenue = if train_type(route.train) == :normal
                      super
                    else
                      entity = route.train.owner
                      france_stop = stops.find { |s| s.offboard? && s.hex.name == self.class::FRANCE_HEX }
                      stops.sum do |stop|
                        next 0 unless stop.city?

                        tokened = stop.tokened_by?(entity, types: %i[normal destination])
                        # If we got a token in English channel, calculate the revenue from the france offboard
                        if tokened && stop.hex.name == self.class::ENGLISH_CHANNEL_HEX
                          france_stop ? france_stop.route_revenue(route.phase, route.train) : 0
                        elsif tokened
                          stop.route_revenue(route.phase, route.train)
                        else
                          0
                        end
                      end
                    end
          destination_bonus = destination_bonus(route.routes)
          revenue += destination_bonus[:revenue] if destination_bonus && destination_bonus[:route] == route
          revenue
        end

        def revenue_str(route)
          str = super

          destination_bonus = destination_bonus(route.routes)
          str += " (#{format_currency(destination_bonus[:revenue])})" if destination_bonus && destination_bonus[:route] == route

          str
        end

        def routes_subsidy(routes)
          return 0 if routes.empty?

          mail_bonus = mail_contract_bonus(routes.first.train.owner, routes)
          return 0 if mail_bonus.empty?

          mail_bonus.sum do |v|
            v[:subsidy]
          end
        end

        def route_trains(entity)
          entity.runnable_trains.reject { |t| pullman_train?(t) }
        end

        def setup
          @nothing_sold_in_sr = true

          # Setup the bidding token per player
          @bidding_token_per_player = init_bidding_token

          # Initialize a dummy player for phase revenue companies
          # to hold the cash it generates
          @phase_revenue = {}
          self.class::PRIVATE_PHASE_REVENUE.each do |company_id|
            @phase_revenue[company_id] = Engine::Player.new(-1, company_id)
          end

          # Randomize and setup the companies
          setup_companies

          # Actual bidbox setup happens in the stock round.
          @bidbox_minors_cache = []

          # Setup exchange token abilities for all corporations
          setup_exchange_tokens

          # Setup all the destination tokens, icons and abilities
          setup_destinations

          # Setup all the game specific things
          setup_game_specific
        end

        def setup_game_specific
          # Init all the special upgrades
          @sharp_city ||= @tiles.find { |t| t.name == '5' }
          @gentle_city ||= @tiles.find { |t| t.name == '6' }
          @green_s_tile ||= @tiles.find { |t| t.name == 'X3' }
          @green_t_tile ||= @tiles.find { |t| t.name == '405' }

          # Initialize the extra city which minor 14 might add
          @minor_14_city_exit = nil

          # Initialize a dummy player for Tax haven to hold the share and the cash it generates
          @tax_haven = Engine::Player.new(-1, self.class::COMPANY_OSTH)

          # Initialize the stock round choice for P9-M&GNR
          @double_cash_choice = nil
        end

        def sorted_corporations
          phase = @phase.status.include?('can_convert_concessions') || @phase.status.include?('can_par')
          return [] unless phase

          ipoed, others = @corporations.select { |c| c.type == :major }.partition(&:ipoed)
          ipoed.sort + others
        end

        def status_str(corporation)
          return if corporation.type != :minor || !corporation.share_price

          "Market value #{format_currency(corporation.share_price.price)}"
        end

        def stock_round
          G1822::Round::Stock.new(self, [
            G1822::Step::DiscardTrain,
            G1822::Step::BuySellParShares,
          ])
        end

        def timeline
          timeline = []

          minors = timeline_companies(self.class::COMPANY_MINOR_PREFIX, bidbox_minors)
          timeline << "Minors: #{minors.join(', ')}" unless minors.empty?

          concessions = timeline_companies(self.class::COMPANY_CONCESSION_PREFIX, bidbox_concessions)
          timeline << "Concessions: #{concessions.join(', ')}" unless concessions.empty?

          if optional_plus_expansion? && !optional_plus_expansion_single_stack?
            b1_privates = timeline_companies_plus(self.class::COMPANY_PRIVATE_PREFIX,
                                                  self.class::PLUS_EXPANSION_BIDBOX_1)
            timeline << "Privates bidbox 1 : #{b1_privates.join(', ')}" unless b1_privates.empty?

            b2_privates = timeline_companies_plus(self.class::COMPANY_PRIVATE_PREFIX,
                                                  self.class::PLUS_EXPANSION_BIDBOX_2)
            timeline << "Privates bidbox 2: #{b2_privates.join(', ')}" unless b2_privates.empty?

            b3_privates = timeline_companies_plus(self.class::COMPANY_PRIVATE_PREFIX,
                                                  self.class::PLUS_EXPANSION_BIDBOX_3)
            timeline << "Privates bidbox 3: #{b3_privates.join(', ')}" unless b3_privates.empty?
          else
            privates = timeline_companies(self.class::COMPANY_PRIVATE_PREFIX, bidbox_privates)
            timeline << "Privates: #{privates.join(', ')}" unless privates.empty?
          end

          timeline
        end

        def timeline_companies(prefix, bidbox_companies)
          bank_companies(prefix).map do |company|
            "#{self.class::COMPANY_SHORT_NAMES[company.id]}#{'*' if bidbox_companies.any? { |c| c == company }}"
          end
        end

        def timeline_companies_plus(prefix, bidbox)
          first = true
          bank_companies(prefix).map do |company|
            next unless bidbox.include?(company.id)

            company_str = "#{self.class::COMPANY_SHORT_NAMES[company.id]}#{'*' if first}"
            first = false
            company_str
          end.compact
        end

        def unowned_purchasable_companies(_entity)
          minors = bank_companies(self.class::COMPANY_MINOR_PREFIX)
          concessions = bank_companies(self.class::COMPANY_CONCESSION_PREFIX)
          privates = bank_companies(self.class::COMPANY_PRIVATE_PREFIX)
          minors + concessions + privates
        end

        def upgrade_cost(tile, hex, entity, _spender)
          operator = entity.company? ? entity.owner : entity
          abilities = operator.all_abilities.select do |a|
            a.type == :tile_discount && (!a.hexes || a.hexes.include?(hex.name))
          end

          tile.upgrades.sum do |upgrade|
            total_cost = upgrade.cost
            abilities.each do |ability|
              discount = ability && upgrade.terrains.uniq == [ability.terrain] ? ability.discount : 0
              log_cost_discount(operator, ability, discount)
              total_cost -= discount
            end
            total_cost
          end
        end

        def upgrades_to?(from, to, special = false, selected_company: nil)
          # This is needed because the S tile upgrade removes the town in yellow
          if from.hex&.name == self.class::UPGRADEABLE_S_HEX_NAME && from.color == :white
            return to.name == self.class::UPGRADEABLE_S_YELLOW_CITY_TILE
          end

          # Special case for P2 Middleton Railway where we remove a town from a tile
          if special && self.class::TRACK_TOWN.include?(from.name) && self.class::TRACK_PLAIN.include?(to.name)
            return Engine::Tile::COLORS.index(to.color) == (Engine::Tile::COLORS.index(from.color) + 1)
          end

          super
        end

        def acquire_private_company?(entity, company)
          company_acquisition = self.class::PRIVATE_COMPANIES_ACQUISITION[company.id]
          return false unless company_acquisition

          @phase.name.to_i >= company_acquisition[:phase] && company_acquisition[:acquire].include?(entity.type)
        end

        def add_exchange_token(entity)
          ability = entity.all_abilities.find { |a| a.type == :exchange_token }
          count = ability ? ability.count + 1 : 1
          new_ability = Ability::Base.new(
            type: 'exchange_token',
            description: "Exchange tokens: #{count}",
            count: count
          )
          entity.remove_ability(ability) if ability
          entity.add_ability(new_ability)
        end

        def after_place_pending_token(city)
          return unless city.hex.name == self.class::MINOR_14_HOME_HEX

          # Save the extra token city exit in london. We need this if we acquire the minor 14 and chooses to remove
          # the token from london. The city where the 14's home token used to be is now open for other companies to
          # token. If we do an upgrade to london, make sure this city still is open.  Save the exit instead of the
          # index because the index can change
          @minor_14_city_exit = city.hex.tile.paths.find { |p| p.city == city }.edges[0].num
        end

        def after_lay_tile(hex, old_tile, tile)
          if old_tile.label
            # add temporary label to plain tile lays on designated symbols
            if PLAIN_SYMBOL_UPGRADES.include?(tile.color) &&
               PLAIN_SYMBOL_UPGRADES[tile.color].include?(old_tile.label.to_s) &&
               !tile.label
              tile.label = old_tile.label.to_s
            end

            # remove the label when we upgrade a temporarily labelled tile
            if PLAIN_SYMBOL_UPGRADES.include?(old_tile.color) &&
               PLAIN_SYMBOL_UPGRADES[old_tile.color].include?(old_tile.label.to_s)
              old_tile.label = nil
            end
          end

          # If we upgraded london, check if we need to add the extra slot from minor 14
          upgrade_minor_14_home_hex(hex) if hex.name == self.class::MINOR_14_HOME_HEX
        end

        def bank_companies(prefix)
          @companies.select do |c|
            c.id[0] == prefix && (!c.owner || c.owner == @bank) && !c.closed?
          end
        end

        def bidbox_minors
          bank_companies(self.class::COMPANY_MINOR_PREFIX)
            .first(self.class::BIDDING_BOX_MINOR_COUNT)
            .select do |company|
            @bidbox_minors_cache.include?(company.id)
          end
        end

        def bidbox_concessions
          bank_companies(self.class::COMPANY_CONCESSION_PREFIX).first(self.class::BIDDING_BOX_CONCESSION_COUNT)
        end

        def bidbox_privates
          if optional_plus_expansion? && !optional_plus_expansion_single_stack?
            companies = bank_companies(self.class::COMPANY_PRIVATE_PREFIX)
            privates = []
            privates << companies.find { |c| self.class::PLUS_EXPANSION_BIDBOX_1.include?(c.id) }
            privates << companies.find { |c| self.class::PLUS_EXPANSION_BIDBOX_2.include?(c.id) }
            privates << companies.find { |c| self.class::PLUS_EXPANSION_BIDBOX_3.include?(c.id) }
            privates.compact
          else
            bank_companies(self.class::COMPANY_PRIVATE_PREFIX).first(self.class::BIDDING_BOX_PRIVATE_COUNT)
          end
        end

        def bidbox_minors_refill!
          @bidbox_minors_cache = bank_companies(self.class::COMPANY_MINOR_PREFIX)
                                   .first(self.class::BIDDING_BOX_MINOR_COUNT)
                                   .map(&:id)

          # Set the reservation color of all the minors in the bid boxes
          @bidbox_minors_cache.each do |company_id|
            corporation_by_id(company_id[1..-1])&.reservation_color = self.class::BIDDING_BOX_MINOR_COLOR
          end
        end

        def bidbox_start_concession
          self.class::BIDDING_BOX_START_CONCESSION
        end

        def bidbox_start_minor
          self.class::BIDDING_BOX_START_MINOR
        end

        def bidbox_start_private
          self.class::BIDDING_BOX_START_PRIVATE
        end

        def calculate_destination_bonus(route)
          entity = route.train.owner
          # Only majors can have a destination token
          return nil unless entity.type == :major

          # Check if the corporation have placed its destination token
          destination_token = entity.tokens.find { |t| t.used && t.type == :destination }
          return nil unless destination_token

          # First token is always the hometoken
          home_token = entity.tokens.first
          token_count = 0
          route.visited_stops.each do |stop|
            next unless stop.city?

            token_count += 1 if stop.tokens.any? { |t| t == home_token || t == destination_token }
          end

          # Both hometoken and destination token must be in the route to get the destination bonus
          return nil unless token_count == 2

          { route: route, revenue: destination_token.city.route_revenue(route.phase, route.train) }
        end

        def choices_entities
          company = company_by_id(self.class::COMPANY_DOUBLE_CASH)
          return [] unless company&.owner&.player?

          [company.owner]
        end

        def company_ability_extra_track?(company)
          company.id == self.class::COMPANY_LSR
        end

        def company_choices(company, time)
          case company.id
          when self.class::COMPANY_CHPR
            company_choices_chpr(company, time)
          when self.class::COMPANY_EGR
            company_choices_egr(company, time)
          when self.class::COMPANY_LCDR
            company_choices_lcdr(company, time)
          when self.class::COMPANY_LUR
            company_choices_lur(company, time)
          when self.class::COMPANY_DOUBLE_CASH
            company_choices_double_cash(company, time)
          when self.class::COMPANY_OSTH
            company_choices_osth(company, time)
          else
            {}
          end
        end

        def company_choices_chpr(company, time)
          return {} if !%i[token track].include?(time) || !company.owner&.corporation?

          choices = {}
          exchange_token_count = exchange_tokens(company.owner)
          choices['exchange'] = 'Move an exchange token to the available section' if exchange_token_count.positive?
          if !company.owner.tokens_by_type.empty? &&
            exchange_token_count < self.class::EXCHANGE_TOKENS[company.owner.id]
            choices['available'] = 'Move an available token to the exchange section'
          end
          choices
        end

        def company_choices_egr(company, time)
          return {} if company.all_abilities.size != 3 || time != :special_choose

          choices = {}
          choices['token'] = 'Receive a discount token that can be used to pay the full cost of a single '\
                             'track tile lay on a rough terrain, hill or mountain hex.'
          choices['discount'] = 'Receive a £20 continuous discount off the cost of all hill and mountain terrain '\
                                '(i.e. NOT off the cost of rough terrain).'
          choices
        end

        def company_choices_lcdr(company, time)
          return {} if time != :token || !company.owner&.corporation?

          choices = {}
          if exchange_tokens(company.owner).positive?
            choices['exchange'] = 'Move an exchange station token to the available station token section'
          end
          choices
        end

        def company_choices_lur(company, time)
          return {} if time != :token && time != :track && time != :issue
          return {} unless company.owner&.corporation?

          exclude_minors = bidbox_minors
          exclude_concessions = bidbox_concessions
          exclude_privates = bidbox_privates

          minors_choices = company_choices_lur_companies(self.class::COMPANY_MINOR_PREFIX, exclude_minors)
          concessions_choices = company_choices_lur_companies(self.class::COMPANY_CONCESSION_PREFIX,
                                                              exclude_concessions)
          privates_choices = company_choices_lur_companies(self.class::COMPANY_PRIVATE_PREFIX, exclude_privates)

          choices = {}
          choices.merge!(minors_choices)
          choices.merge!(concessions_choices)
          choices.merge!(privates_choices)
          choices.compact
        end

        def company_choices_lur_companies(prefix, exclude_companies)
          choices = {}
          companies = bank_companies(prefix).reject do |company|
            exclude_companies.any? { |c| c == company }
          end
          companies.each do |company|
            choices["#{company.id}_top"] = "#{self.class::COMPANY_SHORT_NAMES[company.id]}-Top"
            choices["#{company.id}_bottom"] = "#{self.class::COMPANY_SHORT_NAMES[company.id]}-Bottom"
          end
          choices
        end

        def company_choices_double_cash(company, time)
          return {} if @double_cash_choice || !company.owner&.player? || time != :choose

          choices = {}
          choices['double'] = 'Double your actual cash holding when determining player turn order.'
          choices
        end

        def company_choices_osth(company, time)
          return {} if player_value(@tax_haven).positive? && !company_tax_haven_can_own_multiple?
          return {} if !company.owner&.player? || time != :stock_round || @round.tax_haven_bought

          choices = {}
          @corporations.select { |c| c.type == :major }.each do |corporation|
            price = corporation.share_price&.price || 0
            next unless price.positive?
            next if @tax_haven.num_shares_of(corporation).positive?
            next if price > tax_haven_spender(company).cash

            if corporation.num_ipo_shares.positive?
              choices["#{corporation.id}_ipo"] = "#{corporation.id} IPO (#{format_currency(price)})"
            end
            if @share_pool.num_shares_of(corporation).positive?
              choices["#{corporation.id}_market"] = "#{corporation.id} Market (#{format_currency(price)})"
            end
          end
          choices
        end

        def company_made_choice(company, choice, time)
          case company.id
          when self.class::COMPANY_EGR
            company_made_choice_egr(company, choice, time)
          when self.class::COMPANY_DOUBLE_CASH
            company_made_choice_double_cash(company)
          when self.class::COMPANY_LCDR
            company_made_choice_lcdr(company)
          when self.class::COMPANY_LUR
            company_made_choice_lur(company, choice)
          when self.class::COMPANY_CHPR
            company_made_choice_chpr(company, choice)
          when self.class::COMPANY_OSTH
            company_made_choice_osth(company, choice)
          end
        end

        def company_made_choice_chpr(company, choice)
          if choice == 'exchange'
            move_exchange_token(company.owner)
            @log << "#{company.owner.name} moves an exchange token into to the available station token section"
          else
            corporation = company.owner
            corporation.find_token_by_type.destroy!
            add_exchange_token(corporation)
            @log << "#{company.owner.name} moves an available token into to the exchange station token section"
          end
          @log << "#{company.name} closes"
          company.close!
        end

        def company_made_choice_egr(company, choice, time)
          company.desc = company_choices(company, time)[choice]
          remove_type = choice == 'token' ? :tile_discount : :tile_lay
          company.all_abilities.dup.each do |ability|
            company.remove_ability(ability) if ability.type == remove_type
          end
        end

        def company_made_choice_lcdr(company)
          move_exchange_token(company.owner)
          @log << "#{company.owner.name} moves an exchange token into to the available station token section"
          @log << "#{company.name} closes"
          company.close!
        end

        def company_made_choice_lur(company, choice)
          choice_array = choice.split('_')
          selected_company = company_by_id(choice_array[0])
          top = choice_array[1] == 'top'

          @companies.delete(selected_company)
          if top
            last_bid_box_company = case selected_company.id[0]
                                   when self.class::COMPANY_MINOR_PREFIX
                                     bidbox_minors&.last
                                   when self.class::COMPANY_CONCESSION_PREFIX
                                     bidbox_concessions&.last
                                   else
                                     bidbox_privates&.last
                                   end
            index = @companies.index { |c| c == last_bid_box_company }
            @companies.insert(index + 1, selected_company)
          else
            @companies << selected_company
          end

          @log << "#{company.owner.name} moves #{selected_company.name} to the #{top ? 'top' : 'bottom'}"
          @log << "#{company.name} closes"
          company.close!
        end

        def company_made_choice_double_cash(company)
          @double_cash_choice = company.owner
          @log << "#{company.owner.name} chooses to double actual cash holding when determining player turn order."
        end

        def company_made_choice_osth(company, choice)
          spender = tax_haven_spender(company)
          bundle = company_tax_haven_bundle(choice)
          corporation = bundle.corporation
          floated = corporation.floated?
          receiver = bundle.owner == @share_pool ? @bank : corporation
          @share_pool.transfer_shares(bundle, @tax_haven, spender: spender, receiver: receiver,
                                                          price: bundle.price, allow_president_change: false)

          if spender == @tax_haven
            from = choice.split('_')[1] == 'ipo' ? 'Treasury' : 'market'
            @log << "Tax Haven (#{company.owner.name}) buys a 10% share of #{corporation.name} "\
                    "from the #{from} for #{format_currency(bundle.price)}"
          else
            @log << "#{spender.name} spends #{format_currency(bundle.price)} and Tax Haven gains "\
                    "a share of #{corporation.name}."
          end
          float_corporation(corporation) if corporation.floatable && floated != corporation.floated?
        end

        def tax_haven_spender(company)
          return company.owner if !company_tax_haven_can_own_multiple? || player_value(@tax_haven).zero?

          @tax_haven
        end

        def company_tax_haven_bundle(choice)
          choice_array = choice.split('_')
          corporation = corporation_by_id(choice_array[0])
          share = choice_array[1] == 'ipo' ? corporation.ipo_shares.first : @share_pool.shares_of(corporation).first
          ShareBundle.new(share)
        end

        def company_tax_haven_payout(entity, per_share)
          return unless player_value(@tax_haven).positive?

          amount = @tax_haven.num_shares_of(entity) * per_share
          return unless amount.positive?

          @bank.spend(amount, @tax_haven)
          @log << "#{entity.name} pays out #{format_currency(amount)} to tax haven"
        end

        def company_tax_haven_can_own_multiple?
          self.class::TAX_HAVEN_MULTIPLE || @optional_rules&.include?(:tax_haven_multiple)
        end

        def destination_bonus(routes)
          return nil if routes.empty?

          # If multiple routes gets destination bonus, get the biggest one. If we got E trains
          # this is bigger then normal train.
          destination_bonus = routes.map { |r| calculate_destination_bonus(r) }.compact
          destination_bonus.reverse.max_by { |v| v[:revenue] }
        end

        def english_channel_visit(visits)
          return 0 if !self.class::ENGLISH_CHANNEL_HEX || !self.class::FRANCE_HEX

          visits.count { |v| v.hex.name == self.class::ENGLISH_CHANNEL_HEX || v.hex.name == self.class::FRANCE_HEX }
        end

        def english_channel_etrain?(corporation, english_channel_visits)
          english_channel_visits == 2 &&
            hex_by_id(self.class::ENGLISH_CHANNEL_HEX).tile.cities[0].tokened_by?(corporation)
        end

        def exchange_tokens(entity)
          return 0 unless entity&.corporation?

          ability = entity.all_abilities.find { |a| a.type == :exchange_token }
          return 0 unless ability

          ability.count
        end

        def extra_train_permanent?(train)
          self.class::EXTRA_TRAIN_PERMANENTS.include?(train.name)
        end

        def extra_train_permanent_count(corporation)
          corporation.trains.count { |train| extra_train_permanent?(train) }
        end

        def pullman_train_count(corporation)
          corporation.trains.count { |train| pullman_train?(train) }
        end

        def remove_discarded_train?(train)
          extra_train_permanent?(train) || pullman_train?(train)
        end

        def find_corporation(company)
          corporation_id = company.id[1..-1]
          corporation_by_id(corporation_id)
        end

        def init_bidding_token
          self.class::BIDDING_TOKENS[@players.size.to_s]
        end

        def minor_14_token_ability
          Engine::Ability::Token.new(type: 'token', hexes: [], price: 20)
        end

        def mail_contract_bonus(entity, routes)
          mail_contracts = entity.companies.count { |c| self.class::PRIVATE_MAIL_CONTRACTS.include?(c.id) }
          return [] unless mail_contracts.positive?

          mail_bonuses = routes.map do |r|
            stops = r.visited_stops
            next if stops.empty?

            # LP does not work with Mail Contract, even if it stops at a
            # town. An exception for 1822PNW is made via
            # `LOCAL_TRAIN_CAN_CARRY_MAIL`
            #
            # https://boardgamegeek.com/thread/2640241/article/40423428#40423428
            # https://boardgamegeek.com/thread/2640241/article/43680986#43680986
            # https://docs.google.com/document/d/1puHQJV4eLeunOtu_RyqAT-_mBCI93u8dqSBNwWMsAiE/
            next if !self.class::LOCAL_TRAIN_CAN_CARRY_MAIL && (r.train.name[0] == 'L' || stops.size < 2)

            first = stops.first.route_base_revenue(r.phase, r.train)
            last = stops.size < 2 ? 0 : stops.last.route_base_revenue(r.phase, r.train)
            { route: r, subsidy: (first + last) / 2 }
          end.compact
          mail_bonuses.sort_by { |v| -v[:subsidy] }.take(mail_contracts)
        end

        def move_exchange_token(entity)
          remove_exchange_token(entity)
          entity.tokens << Engine::Token.new(entity, price: self.class::TOKEN_PRICE)
        end

        def on_acquired_phase_revenue(company)
          revenue_player = @phase_revenue[company.id]
          @log << "#{company.owner.name} gains #{format_currency(revenue_player.cash)}"
          revenue_player.spend(revenue_player.cash, company.owner)
          @phase_revenue[company.id] = nil
          @log << "#{company.name} closes"
          company.close!
        end

        def on_acquired_double_cash(company)
          company.revenue = self.class::COMPANY_DOUBLE_CASH_REVENUE[@phase.name.to_i]
        end

        def on_acquired_remove_revenue(company)
          company.revenue = 0
        end

        def on_acquired_train(company, entity)
          train = @company_trains[company.id]

          buy_train(entity, train, :free)
          @log << "#{entity.name} gains a #{train.name} train"

          # Company closes after it is flipped into a train
          company.close!
          @log << "#{company.name} closes"
        end

        def optional_plus_expansion?
          @optional_rules&.include?(:plus_expansion)
        end

        def optional_plus_expansion_no_removals?
          @optional_rules&.include?(:plus_expansion_no_removals)
        end

        def optional_plus_expansion_single_stack?
          @optional_rules&.include?(:plus_expansion_single_stack)
        end

        def place_destination_token(entity, hex, token, city = nil, log: true)
          city ||= destination_city(hex, entity)
          city.place_token(entity, token, free: true, check_tokenable: false, cheater: true)
          hex.tile.icons.reject! { |icon| icon.name == "#{entity.id}_destination" }

          entity.all_abilities.each do |ability|
            entity.remove_ability(ability) if ability.type == :destination
          end

          @graph.clear

          @log << "#{entity.name} places its destination token on #{hex.name}" if log
        end

        def destination_city(hex, _entity)
          hex.tile.cities.first
        end

        def pullman_train?(train)
          train.name == self.class::EXTRA_TRAIN_PULLMAN
        end

        def reduced_bundle_price_for_market_drop(bundle)
          directions = (1..bundle.num_shares).map { |_| :down }
          bundle.share_price = @stock_market.find_share_price(bundle.corporation, directions).price
          bundle
        end

        def setup_bidboxes
          # Set the owner to bank for the companies up for auction this stockround
          bidbox_minors_refill!
          bidbox_minors.each do |minor|
            minor.owner = @bank
          end

          bidbox_concessions.each do |concessions|
            concessions.owner = @bank
          end

          bidbox_privates.each do |company|
            company.owner = @bank
          end

          # Reset the choice for P9-M&GNR
          @double_cash_choice = nil
        end

        def starting_companies
          return self.class::STARTING_COMPANIES_PLUS if optional_plus_expansion?

          self.class::STARTING_COMPANIES
        end

        def remove_exchange_token(entity)
          ability = entity.all_abilities.find { |a| a.type == :exchange_token }
          ability.use!
          ability.description = "Exchange tokens: #{ability.count}"
        end

        def spending_entities
          [super, @tax_haven, (@phase_revenue || {}).values]
        end

        def train_type(train)
          train.name == 'E' ? :etrain : :normal
        end

        def upgrade_minor_14_home_hex(hex)
          return unless @minor_14_city_exit

          extra_city = hex.tile.paths.find { |p| p.edges[0].num == @minor_14_city_exit }.city
          return unless extra_city.tokens.size <= extra_city.normal_slots

          extra_city.tokens[extra_city.normal_slots] = nil
        end

        # If this city is where M14 was placed, their minimum number of slots goes up by 1.
        def min_city_slots(city)
          return city.normal_slots unless city.hex.name == self.class::MINOR_14_HOME_HEX

          if city.hex.tile.paths.find { |p| p.city == city }.edges[0].num == @minor_14_city_exit
            city.normal_slots + 1
          else
            city.normal_slots
          end
        end

        def can_only_lay_plain_or_towns?(entity)
          entity.id == self.class::COMPANY_BER
        end

        def can_upgrade_one_phase_ahead?(entity)
          entity.id == self.class::COMPANY_BER
        end

        def must_be_on_terrain?(entity)
          entity.id == self.class::COMPANY_EGR
        end

        def must_be_on_estuary?(entity)
          entity.id == self.class::COMPANY_GSWR
        end

        def must_remove_town?(entity)
          entity.id == self.class::COMPANY_MTONR
        end

        def home_token_counts_as_tile_lay?(entity)
          entity.id == self.class::MINOR_14_ID
        end

        def game_end_timing(reason)
          case reason
          when :bank
            @round.is_a?(Engine::Round::Operating) ? :full_or : :current_or
          else
            super
          end
        end

        def preprocess_action(action)
          case action
          when Action::LayTile
            if action.tile.name != 'BC'
              action.hex.tile.blockers.each do |entity|
                entity.all_abilities.dup.each do |ability|
                  entity.remove_ability(ability) if ability.type == :blocks_hexes_consent
                end
              end
            end
          end
        end

        def hex_blocked_by_ability?(entity, ability, hex, tile)
          return false if tile.name == 'BC'
          return false unless hex.tile.color == :white
          return false unless ability.player
          return false if entity.player == ability.player
          return false if ability.hexes.none? { |h| h.id == hex.id }
          return false if hex.tile.blockers.any? { |b| b.player == entity.player }

          true
        end

        def legal_tile_rotation?(entity, hex, tile)
          rights_owners = hex.tile.blockers.map(&:player).compact.uniq
          return true if rights_owners.delete(acting_for_entity(entity))

          rights_owners.empty? ? legal_if_stubbed?(hex, tile) : super
        end

        def legal_if_stubbed?(hex, tile)
          hex.tile.stubs.empty? || (hex.tile.stubs.map(&:edge) - tile.exits).empty?
        end

        def london_hex
          @london_hex ||= hex_by_id(LONDON_HEX)
        end

        def something_sold_in_sr!
          @nothing_sold_in_sr = false
        end

        def nothing_sold_in_sr?
          @nothing_sold_in_sr
        end

        # remove non-destination tokens if a corporation has multiple tokens in
        # one city
        def remove_extra_tokens!(tile)
          tile.cities.each do |city|
            corp_tokens_with_count =
              city.tokens.each_with_object(Hash.new { |h, k| h[k] = [[], 0] }) do |token, counted_tokens|
                next unless token

                counted_tokens[token.corporation][0] << token unless token.type == :destination
                counted_tokens[token.corporation][1] += 1
              end

            corp_tokens_with_count.each do |corp, (tokens_to_remove, token_count)|
              # Sort the tokens to make sure that a corporation's home token
              # does not get removed.
              tokens_to_remove.sort_by! { |t| corp.tokens.index(t) }
              (token_count - 1).times do
                @log << "Extra token for #{corp.name} is returned to their available tokens"
                token = tokens_to_remove.pop
                token.remove!
                # exchange tokens have a price of 0
                token.price = self.class::TOKEN_PRICE
              end
            end

            next unless corp_tokens_with_count.any? { |_, tc| tc.last > 1 }

            # A token has been removed. Make sure we don't have an extra slot
            # that was created for the destination token.
            remove_cheater_slot!(city)
          end
        end

        def pending_home_tokeners
          self.class::PENDING_HOME_TOKENERS
        end

        def tax_haven_company
          @tax_haven_company ||= company_by_id(self.class::COMPANY_OSTH)
        end

        def share_owning_players
          if tax_haven_company&.owned_by_player?
            [*@players, @tax_haven]
          else
            @players
          end
        end

        def route_distance_str(route)
          return pullman_route_distance_str(route) if route.train.name[-1] == '+'
          return e_route_distance_str(route) if route.train.name == 'E'

          super
        end

        private

        def find_and_remove_train_by_id(train_id, buyable: true)
          train = train_by_id(train_id)
          return unless train

          @depot.remove_train(train)
          train.buyable = buyable
          train.reserved = true
          train
        end

        def setup_companies
          # Randomize from preset seed to get same order
          @companies.sort_by! { rand }

          minors = @companies.select { |c| c.id[0] == self.class::COMPANY_MINOR_PREFIX }
          concessions = @companies.select { |c| c.id[0] == self.class::COMPANY_CONCESSION_PREFIX }
          privates = @companies.select { |c| c.id[0] == self.class::COMPANY_PRIVATE_PREFIX }

          # Always set the P1, C1 and M24 in the first biddingbox
          if bidbox_start_minor
            m24 = minors.find { |c| c.id == bidbox_start_minor }
            minors.delete(m24)
            minors.unshift(m24)
          end

          c1 = concessions.find { |c| c.id == bidbox_start_concession }
          concessions.delete(c1)
          concessions.unshift(c1)

          p1 = privates.find { |c| c.id == bidbox_start_private }
          privates.delete(p1)
          privates.unshift(p1)

          # If have have activated 1822+, 3 companies will be removed from the game
          if optional_plus_expansion? && !optional_plus_expansion_no_removals?
            # Make sure we have correct order of the bidboxes
            bid_box_1 = privates.select { |c| self.class::PLUS_EXPANSION_BIDBOX_1.include?(c.id) }
            bid_box_2 = privates.select { |c| self.class::PLUS_EXPANSION_BIDBOX_2.include?(c.id) }
            bid_box_3 = privates.select { |c| self.class::PLUS_EXPANSION_BIDBOX_3.include?(c.id) }
            privates = bid_box_1 + bid_box_2 + bid_box_3

            # Remove one of the bidbox 2 privates, except London, Chatham and Dover Railway
            company = privates.find do |c|
              c.id != self.class::COMPANY_LCDR && self.class::PLUS_EXPANSION_BIDBOX_2.include?(c.id)
            end
            privates.delete(company)
            @log << "#{company.name} has been removed from the game"

            # Remove two of the bidbox 3 privates
            2.times.each do |_|
              company = privates.find { |c| self.class::PLUS_EXPANSION_BIDBOX_3.include?(c.id) }
              privates.delete(company)
              @log << "#{company.name} has been removed from the game"
            end
          end

          # Clear and add the companies in the correct randomize order sorted by type
          @companies.clear
          @companies.concat(minors)
          @companies.concat(concessions)
          @companies.concat(privates)

          # Set the min bid on the Concessions and Minors
          @companies.each do |c|
            c.min_price = case c.id[0]
                          when self.class::COMPANY_CONCESSION_PREFIX, self.class::COMPANY_MINOR_PREFIX
                            c.value
                          else
                            0
                          end
            c.max_price = 10_000
          end

          # Setup company abilities
          @company_trains = {}
          @company_trains['P3'] = find_and_remove_train_by_id('2P-0', buyable: false)
          @company_trains['P4'] = find_and_remove_train_by_id('2P-1', buyable: false)
          @company_trains['P1'] = find_and_remove_train_by_id('5P-0')
          @company_trains['P13'] = find_and_remove_train_by_id('P+-0', buyable: false)
          @company_trains['P14'] = find_and_remove_train_by_id('P+-1', buyable: false)
          @company_trains['P19'] = find_and_remove_train_by_id('LP-0', buyable: false)
        end

        def setup_destinations
          @destination_hexes = {}
          @corporations.each do |c|
            next unless c.destination_coordinates

            @destination_hexes[c.destination_coordinates] = c

            home_hex = hex_by_id(c.coordinates)
            ability = Ability::Base.new(
              type: 'base',
              description: "Home: #{home_hex.location_name} (#{home_hex.name})",
            )
            c.add_ability(ability)

            dest_hex = hex_by_id(c.destination_coordinates)
            ability = Ability::Base.new(
              type: 'base',
              description: destination_description(c),
            )
            c.add_ability(ability)

            c.tokens << Engine::Token.new(c, logo: "#{c.destination_icon}.svg",
                                             simple_logo: "#{c.destination_icon}.svg",
                                             type: :destination)
            icon = Part::Icon.new(c.destination_icon.to_s, "#{c.id}_destination", owner: c, loc: c.destination_loc)
            if c.destination_icon_in_city_slot
              city, slot = c.destination_icon_in_city_slot
              dest_hex.tile.cities[city].slot_icons[slot] = icon
            else
              dest_hex.tile.icons << icon
            end

            next unless c.id == self.class::TWO_HOME_CORPORATION

            c.add_ability(Ability::Base.new(
              type: 'destination',
              description: 'Places destination token in its first OR'
            ))
          end
        end

        def destination_description(corporation)
          dest_hex = hex_by_id(corporation.destination_coordinates)

          "Destination: #{dest_hex.location_name} (#{dest_hex.name})"
        end

        # TODO: move this to City class
        # If a city has had a slot added to accommodate a cheater token, and
        # there is now an empty and unreserved slot in the city, move the
        # cheater token to the empty slot and remove the extra slot.
        def remove_cheater_slot!(city)
          return unless city.slots > city.normal_slots

          empty_slot = city.tokens.zip(city.reservations).index(&:none?)
          return unless empty_slot

          raise GameError, 'Cheater token not found' unless city.tokens.last.cheater

          city.tokens[empty_slot] = city.tokens.pop
        end

        def setup_exchange_tokens
          self.class::EXCHANGE_TOKENS.each do |corp, token_count|
            ability = Ability::Base.new(
              type: 'exchange_token',
              description: "Exchange tokens: #{token_count}",
              count: token_count
            )
            corporation = corporation_by_id(corp)
            corporation.add_ability(ability)
          end
        end

        def price_movement_chart
          [
            ['Action', 'Share Price Change'],
            ['Dividend 0 or withheld', '1 ←'],
            ['Dividend < share price', 'none'],
            ['Dividend ≥ share price, < 2x share price ', '1 →'],
            ['Dividend ≥ 2x share price', '2 →'],
            ['Minor company dividend > 0', '1 →'],
            ['Each share sold', '1 ↓'],
            ['Corporation sold out at end of SR (including Tax Haven shares) ', '1 ↑'],
          ]
        end

        def port_tile?(hex)
          hex.tile.color == :blue && !hex.tile.cities.empty?
        end

        def pullman_route_distance_str(route)
          towns = route.visited_stops.count(&:town?)
          cities = route_distance(route) - towns
          towns.positive? ? "#{cities}+#{towns}" : cities.to_s
        end

        def e_route_distance_str(route)
          corp = route.train.owner
          total_laid_tokens = corp.tokens.count { |t| t.used && %i[normal destination].include?(t.type) }
          paying_stops = route.visited_stops.count { |stop| stop.tokened_by?(corp, types: %i[normal destination]) }
          "#{paying_stops}/#{total_laid_tokens}"
        end
      end
    end
  end
end
