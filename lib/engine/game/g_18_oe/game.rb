# frozen_string_literal: true

require_relative 'meta'
require_relative 'entities'
require_relative 'map'
require_relative 'stock_market'
require_relative 'graph'
require_relative 'sea_routes'
require_relative 'nationals'
require_relative 'first_round_insolvency'
require_relative 'bbbt'
require_relative 'train'
require_relative '../base'
require_relative 'depot'
require_relative 'round/consolidation'
require_relative 'round/concession'
require_relative 'round/fast_start'
require_relative 'step/assign'
require_relative 'step/bbbt_ability'
require_relative 'step/consolidate'
require_relative 'step/fast_start_capital'
require_relative 'step/form_national'
require_relative 'step/merge_discard_train'
require_relative 'step/national_buy_trains'
require_relative 'step/merge_minor'
require_relative 'step/merge_offer'
require_relative 'step/merge_token'
require_relative 'step/concession'
require_relative 'step/choose_operating_position'
require_relative 'step/reserve_share'
require_relative 'step/bbbt_response'
require_relative 'step/orient_express_bonus'
require_relative 'step/transfer_tokens'
require_relative 'step/route'
require_relative 'step/special_choose'
require_relative 'step/special_token'
require_relative 'step/buy_port_authority'

module Engine
  module Game
    module G18OE
      class Game < Game::Base
        include_meta(G18OE::Meta)
        include G18OE::Entities
        include G18OE::Map
        include G18OE::SeaRoutes
        include G18OE::Nationals
        include G18OE::FirstRoundInsolvency
        include G18OE::BBBT

        attr_accessor :minor_regional_order, :minor_available_regions, :minor_floated_regions,
                      :consolidation_triggered, :consolidation_complete
        attr_reader :fast_start_minors, :concessions, :merged_minors, :wcf_placeholder, :minor_c_ability, :hochberg_token_hex,
                    :removed_regionals, :bbbt_private, :brandt_hexes

        PATRONAGE_DRAWS = [{ group: :pink, count: 3 }, { group: :yellow, count: 3 },
                           { group: :white, count: 3 }, { group: :green, count: 8 }].freeze
        PATRONAGE_EXCLUDED = [].freeze

        MARKET = [
          ['', '', '', '110,arrow:down|right', '120C,arrow:right', '135,arrow:right', '150,arrow:right', '165,arrow:right',
           '180,arrow:right', '200,arrow:right', '225,arrow:right', '250,arrow:right', '280,arrow:right',
           '310,arrow:right', '350,arrow:right', '390,arrow:right', '440,arrow:right', '490,arrow:right', '550'],
          ['', '', '90p,arrow:down|right', '100', '110C', '120', '135', '150', '165',
           '180', '200', '225', '250', '280', '310', '350', '390', '440', '490'],
          ['', '75,arrow:down|right', '80p', '90', '100C', '110', '120', '135', '150',
           '165', '180', '200', '225', '250', '280', '310'],
          %w[65,arrow:down|right 70 75p 80 90C 100 110 120 135 150 165 180 200],
          %w[60 65 70p 75 80C 90 100 110 120 135 150],
          %w[55 60 65p 70 75C 80 90 100 110],
          %w[50 55 60p 65 70 75 80],
          %w[40 50 55 60 65 70],
          %w[30 40 50 55 60],
        ].freeze

        REMOVED_ON_CLOSE = %w[PeC RSC].freeze

        PASS_THROUGH_TOKENS = {
          'SHTC' => { logo: '/logos/18_oe/shtc.svg', port: true },
          'CCTC' => { logo: '/logos/18_oe/cctc.svg', port: false },
        }.freeze

        RESERVED_TRAIN = '2+2'
        LEVEL_7_TRAIN = '7+7'
        CERT_LIMIT = { 2 => 72, 3 => 48, 4 => 36, 5 => 29, 6 => 24, 7 => 20 }.freeze
        # Standard game: £5,400 total / num_players, rounded up to nearest £5.
        # 2-player variant uses without-concessions formula (£5,200 / 2 = £2,600).
        STARTING_CASH = { 2 => 2600, 3 => 1800, 4 => 1350, 5 => 1080, 6 => 900, 7 => 775 }.freeze
        STARTING_CASH_NO_CONCESSIONS = { 2 => 2600, 3 => 1735, 4 => 1300, 5 => 1040, 6 => 870, 7 => 745 }.freeze
        BANK_CASH = 54_000

        EXTENDED_CERT_LIMIT = { 3 => 64, 4 => 48, 5 => 39, 6 => 32, 7 => 27, 8 => 24 }.freeze
        EXTENDED_STARTING_CASH = { 3 => 2160, 4 => 1620, 5 => 1300, 6 => 1080, 7 => 930, 8 => 810 }.freeze
        EXTENDED_STARTING_CASH_NO_CONCESSIONS = { 3 => 2095, 4 => 1570, 5 => 1260, 6 => 1050, 7 => 900, 8 => 785 }.freeze
        EXTENDED_BANK_CASH = 64_800
        EXTENDED_ADDITIONAL_PULLMANS = 4
        EXTENDED_TRAIN_COUNTS = { '3' => 24, '4' => 14, '5' => 11, '6' => 9, '7+7' => 17, '8+8' => 11 }.freeze

        CURRENCY_FORMAT_STR = '£%s'
        CAPITALIZATION = :incremental
        SELL_BUY_ORDER = :sell_buy
        EBUY_FROM_OTHERS = :never
        EBUY_CAN_SELL_SHARES = false
        BANKRUPTCY_ALLOWED = false
        FORCED_NATIONAL_CHOICE = 'national'
        FIRST_ROUND_INSOLVENCY_CHOICE = 'first_round_insolvency'
        MUST_SELL_IN_BLOCKS = false
        HOME_TOKEN_TIMING = :float
        TILE_RESERVATION_BLOCKS_OTHERS = :always
        TOKEN_PLACEMENT_ON_TILE_LAY_ENTITY = :owner
        REVISITABLE_NODES = %w[town double_town].freeze
        GAME_END_CHECK = { bank: :current_or, final_phase: :one_more_full_or_set }.freeze
        GAME_END_REASONS_TIMING_TEXT = Base::GAME_END_REASONS_TIMING_TEXT.merge(
          one_more_full_or_set: 'Finish the current OR set, play an SR, then two more ORs ' \
                                '(three if level 8 was bought in the second OR of a set)',
        ).freeze
        # Physical game includes 20×£5,000 notes set aside at setup; injected when first level-8 bought
        REMAINDER_CASH = 100_000
        ABANDONED_MINOR_PRICE = 60
        TRAIN_CLASS = G18OE::Train
        DEPOT_CLASS = G18OE::Depot
        PULLMAN = 'P'
        PULLMAN_BONUS_PER_LEVEL = 10
        NATIONAL_FILLER_CITY_REVENUE = 60
        NATIONAL_FILLER_TOWN_REVENUE = 10
        TRAIN_ADD_ONS = { pullman: 'Pullman', one_plus_one_marker: '+1+1 marker' }.freeze
        PULLMAN_ROYALTY = 15
        PULLMAN_TRANSFER_PRICE = 75

        STOCKMARKET_COLORS = {
          par: :blue,
          convert_range: :red,
        }.freeze

        EVENTS_TEXT = Base::EVENTS_TEXT.merge(
          'pullmans_available' => ['Pullmans Available', 'Pullman cars may be bought'],
          'national_formation' => ['National Formation', 'Players may convert majors to nationals'],
          'minor_d_token' => ['Minor D +£40 Token', 'Minor D\'s +£20 token is removed; its +£40 token may be placed'],
          'level_8_available' => ['Level 8 Trains Available', 'Level 8 trains may be bought'],
          'unlimited_level_7s_available' => ['Unlimited 7+7 Trains', 'Unlimited 7+7 trains may be bought'],
          'consolidation_triggered' => [
            'Consolidation Round',
            'Consolidation round follows at end of current OR set; regionals must convert to majors; ' \
            'minors must merge or be abandoned',
          ],
          'remainder_cash_added' => [
            'Remainder Cash Added',
            '£100,000 remainder cash added to bank',
          ]
        ).freeze

        STATUS_TEXT = Base::STATUS_TEXT.merge(
          'train_obligation' => [
            'Reserved Trains',
            'In its first OR, each minor and regional must buy its reserved 2+2 train before any other train, ' \
            'even if the regional has already converted to a major',
          ],
        ).freeze

        MARKET_TEXT = {
          par: 'Regional par values',
          convert_range: 'Major par values',
        }.freeze

        PHASES = [
          {
            name: '2',
            train_limit: { minor: 2, regional: 2, major: 4 },
            tiles: [:yellow],
            operating_rounds: 2,
            status: ['train_obligation'],
          },
          {
            name: '3',
            on: '3',
            train_limit: { minor: 2, regional: 2, major: 4 },
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: ['train_obligation'],
          },
          {
            name: '4',
            on: '4',
            train_limit: { minor: 1, regional: 1, major: 3, national: 4 },
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: [],
          },
          {
            name: '5',
            on: '5',
            train_limit: { minor: 1, regional: 1, major: 3, national: 4 },
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: [],
          },
          {
            name: '6',
            on: '6',
            train_limit: { minor: 1, regional: 1, major: 2, national: 3 },
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: [],
          },
          {
            name: '7',
            on: '7+7',
            train_limit: { minor: 1, regional: 1, major: 2, national: 3 },
            tiles: %i[yellow green brown gray],
            operating_rounds: 2,
            status: [],
          },
          {
            name: '8',
            on: '8+8',
            train_limit: { minor: 1, regional: 1, major: 2, national: 3 },
            tiles: %i[yellow green brown gray],
            operating_rounds: 2,
            status: [],
          },
        ].freeze

        TRAINS = [
          # Level 2 — yellow; rusts when first Level 4 train is bought
          {
            name: '2+2',
            level: 2,
            distance: [{ 'nodes' => ['town'], 'pay' => 2, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
            price: 100,
            rusts_on: '4',
            num: 30,
          },
          # Level 3 — green double-sided (3 / 3+3); rust at Level 6
          {
            name: '3',
            level: 3,
            distance: [{ 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 }],
            price: 200,
            rusts_on: '6',
            variants: [{
              name: '3+3',
              distance: [{ 'nodes' => ['town'], 'pay' => 3, 'visit' => 99 },
                         { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 }],
              price: 225,
              rusts_on: '6',
            }],
            num: 20,
          },
          # Level 4 — green double-sided (4 / 4+4); rust at Level 8
          {
            name: '4',
            level: 4,
            distance: [{ 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 4, 'visit' => 4 }],
            price: 300,
            rusts_on: '8+8',
            events: [{ 'type' => 'pullmans_available' }, { 'type' => 'national_formation' }],
            variants: [{
              name: '4+4',
              distance: [{ 'nodes' => ['town'], 'pay' => 4, 'visit' => 99 },
                         { 'nodes' => %w[city offboard town], 'pay' => 4, 'visit' => 4 }],
              price: 350,
              rusts_on: '8+8',
            }],
            num: 10,
          },
          # Level 5 — brown double-sided (5 / 5+5); permanent
          {
            name: '5',
            level: 5,
            distance: [{ 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 5, 'visit' => 5 }],
            price: 400,
            variants: [{
              name: '5+5',
              distance: [{ 'nodes' => ['town'], 'pay' => 5, 'visit' => 99 },
                         { 'nodes' => %w[city offboard town], 'pay' => 5, 'visit' => 5 }],
              price: 475,
            }],
            num: 8,
            events: [{ 'type' => 'consolidation_triggered' }, { 'type' => 'minor_d_token' }],
          },
          # Level 6 — brown double-sided (6 / 6+6); permanent
          {
            name: '6',
            level: 6,
            distance: [{ 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 6, 'visit' => 6 }],
            price: 525,
            variants: [{
              name: '6+6',
              distance: [{ 'nodes' => ['town'], 'pay' => 6, 'visit' => 99 },
                         { 'nodes' => %w[city offboard town], 'pay' => 6, 'visit' => 6 }],
              price: 600,
            }],
            num: 6,
            events: [{ 'type' => 'national_formation' }],
          },
          # Level 7 — gray double-sided (7+7 / 4D); permanent
          # NOTE: Level 8 trains become available only after the 4th Level 7 purchase
          {
            name: '7+7',
            level: 7,
            distance: [{ 'nodes' => ['town'], 'pay' => 7, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 7, 'visit' => 7 }],
            price: 750,
            variants: [{
              name: '4D',
              distance: [{ 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
                         { 'nodes' => %w[city offboard], 'pay' => 4, 'visit' => 4 }],
              multiplier: 2,
              price: 850,
            }],
            num: 14,
            events: [{ 'type' => 'level_8_available', 'when' => 4 }],
          },
          # Level 8 — gray double-sided (8+8 / 5D); permanent
          # NOTE: purchase of the FIRST level-8 triggers game end
          {
            name: '8+8',
            level: 8,
            distance: [{ 'nodes' => ['town'], 'pay' => 8, 'visit' => 99 },
                       { 'nodes' => %w[city offboard town], 'pay' => 8, 'visit' => 8 }],
            price: 900,
            variants: [{
              name: '5D',
              distance: [{ 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
                         { 'nodes' => %w[city offboard], 'pay' => 5, 'visit' => 5 }],
              multiplier: 2,
              price: 1000,
            }],
            num: 8,
            available_on: '7',
            events: [{ 'type' => 'remainder_cash_added' }, { 'type' => 'national_formation' }],
          },
          { name: PULLMAN, distance: 0, price: 150, num: 10, available_on: '4', extra: true },
        ].freeze

        # 2 chits per zone; 16 total for 12 minors.
        # Asterisked zones (UK/PHS/FR): 6 chits combined but capped at 4 selections —
        # when the 4th is taken the remaining chits for those zones are removed from play.
        MINOR_TRACK_RIGHTS_CHITS = {
          'UK' => 2,
          'PHS' => 2,
          'FR' => 2,
          'AH' => 2,
          'IT' => 2,
          'SP' => 2,
          'SC' => 2,
          'RU' => 2,
        }.freeze
        ASTERISKED_ZONES = %w[UK PHS FR].freeze
        ASTERISKED_ZONES_CAP = 4

        ZONE_DISCOUNT_ZONES         = %w[SP IT SC RU].freeze
        ZONE_DISCOUNT_RATE          = 0.2 # 20% §11.1.5
        ZONE_TERRAIN_DISCOUNT_RATE  = 0.5 # 50% §11.1.5; E/F augment zone discount to this rate
        TERRAIN_COST_MULTIPLIER = 0.67
        TILE_POINT_BUDGET = { minor: 3, regional: 3, major: 6, national: 9 }.freeze
        MINOR_MAX_TREASURY = 180
        TILE_FEE_PER_WATER_DISTANCE = 5
        TOKEN_FEE_PER_WATER_DISTANCE = 20
        BLUE_TERRAIN = %i[water river lake].freeze
        GREEN_TERRAIN = %i[mountain hill].freeze
        SEA_CHANNEL_PASSAGE_COST = 20
        SEA_REDUCTION_BY_PHASE = { '2' => 1, '3' => 1, '4' => 1, '5' => 1, '6' => 1, '7' => 2, '8' => 2 }.freeze

        PORT_AUTHORITY_COST = 125
        PORT_AUTHORITY_REDUCTION = 2
        PORT_AUTHORITIES = { north_sea: 8, mediterranean: 8 }.freeze
        PORT_AUTHORITY_NAMES = { north_sea: 'North Sea', mediterranean: 'Mediterranean' }.freeze
        PORT_AUTHORITY_LIMIT = 1

        TOKEN_TRANSFER_FEES = { normal: 20, grand: 40, metropolis: 60 }.freeze

        CORPORATIONS_TRACK_RIGHTS = {
          # United Kingdom
          'LNWR' => 'UK',
          'GWR' => 'UK',
          'GSWR' => 'UK',
          # France / Belgium
          'PLM' => 'FR',
          'MIDI' => 'FR',
          'OU' => 'FR',
          'BEL' => 'FR',
          # Prussia / Holland / Switzerland
          'BHB' => 'PHS',
          'POB' => 'PHS',
          'KSS' => 'PHS',
          'KBS' => 'PHS',
          # Austria-Hungary
          'SB' => 'AH',
          'MAV' => 'AH',
          # Italy
          'SFAI' => 'IT',
          'SFR' => 'IT',
          # Spain / Portugal
          'CHN' => 'SP',
          'MZA' => 'SP',
          'RCP' => 'SP',
          # Russia
          'MSP' => 'RU',
          'MKV' => 'RU',
          'LRZD' => 'RU',
          'WW' => 'RU',
          # Scandinavia
          'DSJ' => 'SC',
          'BJV' => 'SC',
        }.freeze

        NATIONAL_SERVICE_ZONES = {}.freeze

        NATIONAL_REGION_HEXES = {
          # United Kingdom / Ireland
          'UK' => %w[D25 E24 E26 E28 F23 F25 F27 F29 G16 G18 G20 G24 G26 G28
                     H15 H17 H19 H21 H25 H27 H29 I14 I16 I18 I20 I26 I28
                     J13 J15 J17 J19 J23 J25 J27 J29 K22 K24 K26 K28 K30
                     L23 L25 L27 L29 L31 M22 M24 M26 M28 M30],
          # Scandinavia (Sweden / Norway / Denmark)
          'SC' => %w[A42 A44 A46 A48 A50 A52 A54 A56 B41 B43 B45 B47 B49 B51 B53 B55 B57
                     C42 C44 C46 C48 C50 C52 C54 C56 C58 D41 D43 D45 D47 D49 D51 D53 D55 D57
                     E42 E44 E48 E50 E52 E54 E56 E58 F49 F51 F53 F55
                     G44 G46 G50 G52 G54 G56 H43 H45 H47 H51 H53 H55 I44 I46 I48 I50 I52 J49],
          # France / Belgium
          'FR' => %w[N31 N33 N35 N37 O24 O28 O30 O32 O34 O36 O38
                     P19 P21 P23 P25 P27 P29 P31 P33 P35 P37
                     Q20 Q22 Q24 Q26 Q28 Q30 Q32 Q34 Q36 Q38
                     R23 R25 R27 R29 R31 R33 R35 R37 R39
                     S24 S26 S28 S30 S32 S34 S36 S38 T23 T25 T27 T29 T31 T33 T35 T37
                     U22 U24 U26 U28 U30 U32 U34 U36 U38
                     V21 V23 V25 V27 V29 V31 V33 V35 V37
                     W22 W24 W26 W28 W30 W32 W34 W36 W38
                     X25 X27 X29 X33 X35 X37 Y28 Z41 AF25],
          # Prussia / Holland / Switzerland
          'PHS' => %w[I64 J45 J47 J63 J65 K40 K42 K44 K46 K48 K50 K54 K56 K58 K60 K62 K64
                      L37 L39 L41 L43 L45 L47 L49 L51 L53 L55 L57 L59 L61
                      M34 M36 M38 M40 M42 M44 M46 M48 M50 M52 M54 M56 M58
                      N37 N39 N41 N43 N45 N47 N49 N51 N53 N55 N57
                      O38 O40 O42 O44 O46 O48 O50 O52 O54 O56 O58
                      P39 P41 P43 P45 P47 P49 P57 P59 Q38 Q40 Q42 Q44 Q46 Q48 Q50
                      R39 R41 R43 R45 R47 R49 R51 S38 S40 S42 S44 S46 S48
                      T37 T39 T41 T43 U38 U40 U42],
          # Austria-Hungary
          'AH' => %w[O52 O54 P49 P51 P53 P55 P57 P59 P61 P63 P65 P67 P69 P71 P73
                     Q50 Q52 Q54 Q56 Q58 Q60 Q62 Q64 Q66 Q68 Q70 Q72 Q74
                     R51 R53 R55 R57 R59 R61 R63 R65 R67 R69 R71 R73
                     S44 S46 S48 S50 S52 S54 S56 S58 S60 S62 S64 S66 S68 S70 S72 S74
                     T45 T47 T49 T51 T53 T55 T57 T59 T61 T63 T65 T67 T69 T71 T73 T75
                     U44 U46 U50 U52 U54 U56 U58 U60 U62 U64 U66 U68 U70 U72 U74
                     V51 V53 V55 V57 V59 V61 V63 V65 V67 V69
                     W54 W56 W58 W60 W68 X55 X57 X59 X61 Y56 Y58 Y60 Y62 Y64],
          # Italy
          'IT' => %w[T47 U38 U40 U42 U44 U46 U48 V37 V39 V41 V43 V45 V47
                     W38 W40 W42 W44 W46 W48 X43 X45 X47 X49 Y44 Y46 Y48 Y50
                     Z45 Z47 Z49 Z51 AA48 AA50 AA52 AA54
                     AB39 AB41 AB51 AB53 AB55 AB57 AC38 AC40 AC54 AC56 AC58
                     AD39 AD55 AE52 AF49 AF51 AF53 AG40 AG50 AG52],
          # Spain / Portugal
          'SP' => %w[U6 U8 U10 U12 V5 V7 V9 V11 V13 V15 V17 V19
                     W6 W8 W10 W12 W14 W16 W18 W20 W22
                     X5 X7 X9 X11 X13 X15 X17 X19 X21 X23 X25
                     Y2 Y4 Y6 Y8 Y10 Y12 Y14 Y16 Y18 Y20 Y22 Y24 Y26 Y28
                     Z1 Z3 Z5 Z7 Z9 Z11 Z13 Z15 Z17 Z19 Z21 Z23 Z25 Z27
                     AA2 AA4 AA6 AA8 AA10 AA12 AA14 AA16 AA18 AA20 AA22
                     AB1 AB3 AB5 AB7 AB9 AB11 AB13 AB15 AB17 AB19 AB27
                     AC6 AC8 AC10 AC12 AC14 AC16 AC18 AC20
                     AD1 AD5 AD7 AD9 AD11 AD13 AD15 AD17 AF5 AF11],
          # Russia
          'RU' => %w[A64 A66 A68 A70 A72 A74 B63 B65 B67 B69 B71 B73 B75 B77 B79 B81 B83
                     C64 C66 C72 C74 C76 C78 C80 C82 D67 D69 D71 D73 D75 D77 D79 D81 D83 D85
                     E66 E68 E70 E72 E74 E76 E78 E80 E82 E84 E86
                     F69 F71 F73 F75 F77 F79 F81 F83 F85 F87
                     G64 G66 G68 G70 G72 G74 G76 G78 G80 G82 G84 G86 G88
                     H63 H65 H67 H69 H71 H73 H75 H77 H79 H81 H83 H85 H87
                     I64 I66 I68 I70 I72 I74 I76 I78 I80 I82 I84 I86
                     J67 J69 J71 J73 J75 J77 J79 J81 J83 J85 J87
                     K64 K66 K68 K70 K72 K74 K76 K78 K80 K82 K84 K86
                     L61 L63 L65 L67 L69 L71 L73 L75 L77 L79 L81 L83 L85 L87
                     M58 M60 M62 M64 M66 M68 M70 M72 M74 M76 M78 M80 M82 M84 M86
                     N59 N61 N63 N65 N67 N69 N71 N73 N75 N77 N79 N81 N83 N85 N87
                     O58 O60 O62 O64 O66 O68 O70 O72 O74 O76 O78 O80 O82 O84 O86
                     P73 P75 P77 P79 P81 P83 P85 P87 Q74 Q76 Q78 Q80 Q82 Q84 Q86
                     R75 R77 R79 R81 R83 R85 R87 S76 S78 S80 S82 S84 S86 S88 T79 T81 T87 U78 U80],
        }.freeze

        # Cities excluded from minor home-token placement regardless of zone membership.
        # These are Balkan / Ottoman / south-east European cities outside the concession
        # railroad system. Most are already outside all zone hex lists; S76 (Jassy) is the
        # only one currently inside a zone (RU) that requires active filtering.
        # AA82 (Constantinople) is also excluded via metropolis_hex? but listed here for clarity.
        MINOR_EXCLUDED_HOME_CITIES = %w[
          S76 W64 W74 Y70
          AA62 AB69 AD79 AE72 AA82
        ].freeze

        TRACK_RIGHTS_COST = {
          'UK' => 40,
          'PHS' => 40,
          'FR' => 20,
          'AH' => 20,
          'IT' => 10,
          'SP' => 10,
          'RU' => 10,
          'SC' => 10,
        }.freeze

        TRACK_RIGHTS_ZONE_NAMES = {
          'UK' => 'United Kingdom',
          'PHS' => 'Prussia, Holland, Switzerland',
          'FR' => 'France, Belgium',
          'AH' => 'Austria-Hungary',
          'IT' => 'Italy',
          'SP' => 'Spain, Portugal',
          'SC' => 'Sweden, Norway, Denmark',
          'RU' => 'Russia',
        }.freeze
        TRACK_RIGHTS_ZONES = TRACK_RIGHTS_ZONE_NAMES.keys.freeze

        MAX_FLOATED_REGIONALS = 18
        MIN_REMAINING_REGIONALS = 18
        ORIENT_EXPRESS_ORIGINS = %w[Paris London Berlin Madrid Sankt-Peterburg].freeze
        ORIENT_EXPRESS_DESTINATIONS = %w[Constantinople].freeze
        MINOR_D_20_TOKEN = 'D+20'
        MINOR_D_40_TOKEN = 'D+40'
        MINOR_D_BONUS = { MINOR_D_20_TOKEN => 20, MINOR_D_40_TOKEN => 40 }.freeze
        HOCHBERG_TOKEN = 'HMLC'
        HOCHBERG_MIN_TERRAIN_COST = 45
        HOCHBERG_REVENUE = { '2' => 10, '3' => 20, '4' => 20, '5' => 40, '6' => 40, '7' => 60, '8' => 60 }.freeze
        BRANDT_TOKEN = 'BBE'
        ASSIGNMENT_TOKENS = {
          HOCHBERG_TOKEN => '/logos/18_oe/hmlc.svg',
          BRANDT_TOKEN => '/logos/18_oe/bbe.svg',
          MINOR_D_20_TOKEN => '/icons/18_oe/plus_twenty.svg',
          MINOR_D_40_TOKEN => '/icons/18_oe/plus_forty.svg',
        }.freeze
        ORIENT_EXPRESS_BONUS = { '2' => 30, '3' => 30, '4' => 30, '5' => 60, '6' => 60, '7' => 100, '8' => 100 }.freeze
        CONVERSION_NEW_SHARES = 6
        MAJOR_MAX_OWNERSHIP_PERCENT = 60
        TWO_PLAYER_MAX_OWNERSHIP_PERCENT = 70
        EXTENDED_FINAL_OPERATING_ROUNDS = 3

        FAST_START_PACKETS = {
          3 => [
            { companies: %w[RSC WS SHTC HMLC A D H J], cash: 920 },
            { companies: %w[BBBT CCTC BBE B E G K], cash: 920 },
            { companies: %w[PeC WCF SML C F L M], cash: 920 },
          ],
          4 => [
            { companies: %w[BBBT CCTC WCF A H J], cash: 680 },
            { companies: %w[WS BBE C G K], cash: 700 },
            { companies: %w[SHTC HMLC B F L], cash: 700 },
            { companies: %w[RSC PeC SML D E M], cash: 680 },
          ],
          5 => [
            { companies: %w[SHTC C J K], cash: 540 },
            { companies: %w[PeC WS BBE G M], cash: 560 },
            { companies: %w[RSC BBBT HMLC A H], cash: 580 },
            { companies: %w[WCF B F L], cash: 540 },
            { companies: %w[CCTC SML D E], cash: 540 },
          ],
          6 => [
            { companies: %w[BBE C K], cash: 460 },
            { companies: %w[HMLC G M], cash: 480 },
            { companies: %w[BBBT WCF A H], cash: 460 },
            { companies: %w[WS CCTC B L], cash: 460 },
            { companies: %w[RSC PeC SHTC F J], cash: 460 },
            { companies: %w[SML D E], cash: 440 },
          ],
          7 => [
            { companies: %w[WS BBE K], cash: 425 },
            { companies: %w[HMLC SML G], cash: 365 },
            { companies: %w[RSC PeC A H], cash: 405 },
            { companies: %w[BBBT L M], cash: 405 },
            { companies: %w[SHTC F J], cash: 385 },
            { companies: %w[CCTC D E], cash: 385 },
            { companies: %w[WCF B C], cash: 385 },
          ],
        }.freeze

        def setup
          super
          setup_first_round_insolvency
          @minor_regional_order = []
          @minor_available_regions = self.class::MINOR_TRACK_RIGHTS_CHITS.transform_values(&:itself)
          @minor_asterisked_selected = 0
          @minor_floated_regions = {}
          @merged_minors = Hash.new { |hash, corporation| hash[corporation] = [] }
          @minor_charter_assets = {}
          @minor_m_pullman = nil
          @removed_regionals = []
          @majors_track_rights_restricted = true
          @removed_regional_zones = []
          @orient_express_markers = []
          @swift_metropolitan_train = nil
          @port_authorities = Hash.new { |hash, corporation| hash[corporation] = [] }
          @removed_port_authorities = Hash.new(0)
          @concessions = companies.select { |company| concession?(company) }
          @fulfilled_train_obligation = Set.new
          @first_or_complete = false
          @reserved_shares = []
          @reservation_cards = {}
          @face_down_privates = []
          @bbbt_private = company_by_id('BBBT')
          @custodial_share = nil
          @brandt_hexes = []
          @hochberg_token_hex = nil
          @hochberg_printed_revenue = {}
          @hochberg_original_tile = nil
          @hochberg_replacement_tile = nil
          @hochberg_added_town = nil
          setup_nationals

          corporations.each do |corp|
            corp.par_via_exchange = companies.find { |c| c.sym == corp.id } if corp.type == :minor
          end

          setup_fast_start! if fast_start?
          setup_patronage_tiles!
          place_wcf_placeholder!
          setup_minor_k!
          @minor_c_ability = corporation_by_id('C')&.abilities&.first
          @minor_g_ability = corporation_by_id('G')&.abilities&.first
          @minor_b_ability = corporation_by_id('B')&.abilities&.first
          @minor_e_ability = corporation_by_id('E')&.abilities&.first
          @minor_f_ability = corporation_by_id('F')&.abilities&.first
          @minor_h_ability = corporation_by_id('H')&.abilities&.first
          @minor_l_ability = corporation_by_id('L')&.abilities&.first
          @minor_d_ability = minor_d_private&.abilities&.first
          @minor_d_token = self.class::MINOR_D_20_TOKEN
        end

        def setup_minor_k!
          mail = company_by_id('MAIL')
          minor_k = corporation_by_id('K')
          return if mail.nil? || minor_k.nil?

          mail.owner = minor_k
          minor_k.companies << mail
        end

        def initial_auction_companies
          @companies.select(&:auction_row)
        end

        def companies_to_payout(ignore: [])
          super.reject do |company|
            owner = company.owner
            (owner.corporation? && (!owner.floated? || abandoned_minor?(owner))) ||
              face_down_private?(company)
          end
        end

        def place_wcf_placeholder!
          return unless lille_city

          @wcf_placeholder = Engine::Token.new(nil, price: 0, logo: '/logos/18_oe/wcf_reserved.svg', type: :neutral)
          lille_city.exchange_token(@wcf_placeholder, extra_slot: true)
        end

        def wcf_position_token?(corporation)
          lille_city&.extra_tokens&.any? { |token| token.corporation == corporation && token.type != :pass_through }
        end

        def wcf_position_occupied?
          lille_city&.extra_tokens&.any? { |token| token.corporation && token.type != :pass_through }
        end

        def pass_through_token_definitions
          self.class::PASS_THROUGH_TOKENS
        end

        def port_hex?(hex)
          (ports[hex.id] || {}).values.any? { |entry| entry[:port] }
        end

        def pass_through_token_company?(company)
          !!company&.company? && pass_through_token_definitions.key?(company.sym)
        end

        def pass_through_token_placeable?(corporation)
          !corporation.nil? && !national?(corporation)
        end

        def pass_through_token_logo(company)
          pass_through_token_definitions[company.sym][:logo]
        end

        def pass_through_hex?(company, hex)
          return false if hex.tile.cities.empty? || metropolis_hex?(hex)

          port_hex?(hex) == pass_through_token_definitions[company.sym][:port]
        end

        def pass_through_tokens(corporation)
          return [] unless corporation.respond_to?(:tokens)

          corporation.tokens.select { |token| token.type == :pass_through }
        end

        def pass_through_company(token)
          sym, = pass_through_token_definitions.find { |_sym, definition| definition[:logo] == token.logo }
          company_by_id(sym)
        end

        def pass_through_cities(corporation)
          pass_through_tokens(corporation).map(&:city)
        end

        def pass_through_city?(city, corporation)
          pass_through_cities(corporation).include?(city)
        end

        def port_token_city?(city, corporation)
          return false unless city_tokened_by?(city, corporation)

          pass_through_tokens(corporation).none? do |token|
            token.city == city && !pass_through_token_definitions[pass_through_company(token).sym][:port]
          end
        end

        def skip_token?(_graph, corporation, city)
          pass_through_city?(city, corporation)
        end

        def counted_stops(route)
          stops = without_pass_through_cities(visited_stops(route), route.corporation)
          return stops if !hochberg_token_hex || hochberg_owner_route?(route)

          stops.reject { |stop| stop == hochberg_town }
        end

        def hochberg_owner_route?(route)
          company = hochberg_private
          !hochberg_token_hex.nil? && !company.owner.nil? && route.corporation&.owner == company.owner
        end

        def hochberg_bonus(route, stops)
          return 0 if !hochberg_owner_route?(route) || !stops.include?(hochberg_town)

          self.class::HOCHBERG_REVENUE[route.phase.name]
        end

        def without_pass_through_cities(stops, corporation)
          cities = pass_through_cities(corporation)
          cities.empty? ? stops : stops.reject { |stop| cities.include?(stop) }
        end

        def revenue_stops(route)
          counted_stops(route)
        end

        def check_distance(route, visits, train = nil)
          super(route, without_pass_through_cities(visits, route.corporation), train)
        end

        def check_route_token(route, token)
          corporation = route.corporation
          if token && pass_through_cities(corporation).empty? &&
             !(hochberg_token_hex && hochberg_owner_route?(route) && token == hochberg_town)
            return super
          end

          super(route, counted_stops(route).find { |stop| city_tokened_by?(stop, corporation) })
        end

        def place_pass_through_token!(company, corporation, city)
          token = Engine::Token.new(
            corporation,
            price: 0,
            logo: pass_through_token_logo(company),
            type: :pass_through,
          )
          city.exchange_token(token, extra_slot: true)
          corporation.tokens << token
          hex = city.hex
          @log << "#{corporation.name} (#{company.sym}) places the #{company.name} token on "\
                  "#{hex.name} (#{hex.location_name})"
          clear_graph_for_entity(corporation)
        end

        def take_pass_through_token!(corporation, token)
          minor = token.corporation
          minor.tokens.delete(token)
          token.corporation = corporation
          corporation.tokens << token
          clear_graph
          hex = token.city.hex
          @log << "#{corporation.name} takes the #{pass_through_company(token).name} token on "\
                  "#{hex.name} (#{hex.location_name}) from #{minor.name}"
        end

        def return_station_token!(corporation, station_token)
          city = station_token.city
          hex = city.hex
          wcf_position = city == lille_city && wcf_position_token?(corporation)
          station_token.remove!
          return_token_to_charter!(corporation, station_token)
          reopen_wcf_position! if wcf_position
          clear_graph
          @log << "#{corporation.name} returns its token on #{hex.name} (#{hex.location_name}) to its charter"
        end

        def reopen_wcf_position!
          place_wcf_placeholder!
          @log << "-- Event: Lille's White Cliffs Ferry position is open again --"
        end

        def remove_token_from_play!(token)
          return token.remove! unless token.type == :pass_through

          company = pass_through_company(token)
          hex = token.city.hex
          @log << "The #{company.name} token on #{hex.name} (#{hex.location_name}) "\
                  'is removed from the game'
          token.destroy!
        end

        def setup_fast_start!
          @fast_start_minors = []
          fast_start_packets.sort_by { rand }.zip(@players).each do |packet, player|
            @bank.spend(packet[:cash], player)
            packet[:companies].each do |sym|
              company = company_by_id(sym)
              company.owner = player
              player.companies << company
              next unless company_becomes_minor?(company)

              minor = corporation_by_id(company.sym)
              @bank.spend(company.value, minor)
              @fast_start_minors << minor
            end
            names = packet[:companies].map { |sym| company_by_id(sym).name }.join('; ')
            @log << "#{player.name} receives #{names} and #{format_currency(packet[:cash])}"
          end
        end

        def fast_start_extra_cash_limit(minor)
          self.class::MINOR_MAX_TREASURY - company_by_id(minor.id).value
        end

        def add_fast_start_cash!(minor, amount)
          player = company_by_id(minor.id).owner
          if amount.positive?
            player.spend(amount, minor)
            @log << "#{player.name} adds #{format_currency(amount)} to #{minor.name}'s treasury"
          else
            @log << "#{player.name} adds nothing to #{minor.name}'s treasury"
          end
        end

        def fast_start_packets
          self.class::FAST_START_PACKETS[players.size]
        end

        def setup_patronage_tiles!
          drawn = self.class::PATRONAGE_DRAWS.flat_map do |draw|
            candidates = self.class::PATRONAGE_TILES.select do |hex_id, data|
              data[:group] == draw[:group] && (draw[:zones].nil? || draw[:zones].include?(data[:zone])) &&
                !patronage_excluded_hexes.include?(hex_id) && hex_by_id(hex_id)
            end
            candidates.keys.sort_by { rand }.take(draw[:count])
          end
          drawn.each { |hex_id| place_patronage_tile!(hex_id) }

          entries = drawn.map do |id|
            "#{hex_by_id(id).location_name} (#{id}) #{self.class::PATRONAGE_TILES[id][:payouts].values.join('/')}"
          end
          @log << "Patronage tiles: #{entries.join(', ')}"
        end

        def patronage_excluded_hexes
          self.class::PATRONAGE_EXCLUDED
        end

        def place_patronage_tile!(hex_id)
          hex_by_id(hex_id).tile.patronage = self.class::PATRONAGE_TILES[hex_id][:payouts]
        end

        def patronage_color
          @phase.tiles.last
        end

        def remove_patronage!(hex)
          payouts = hex.tile.patronage
          hex.tile.patronage = nil
          payouts
        end

        def fulfill_patronage!(entity, hex, lowest: false)
          payouts = remove_patronage!(hex)
          return unless payouts

          amount = lowest ? payouts.values.min : payouts[patronage_color]
          @bank.spend(amount, entity)
          @log << "#{entity.name} fulfills the #{hex.location_name} patronage tile and receives #{format_currency(amount)}"
        end

        def self.min_players(optional_rules, num_players)
          meta.min_players(optional_rules, num_players)
        end

        def self.max_players(optional_rules, num_players)
          meta.max_players(optional_rules, num_players)
        end

        def extended_full_game?
          @optional_rules.include?(:extended_full_game) &&
            self.class::OPTIONAL_RULES.any? { |rule| rule[:sym] == :extended_full_game }
        end

        def bank_starting_cash
          extended_full_game? ? self.class::EXTENDED_BANK_CASH : super
        end

        def game_cert_limit
          extended_full_game? ? self.class::EXTENDED_CERT_LIMIT : super
        end

        def medium_start?
          @optional_rules.include?(:medium_start)
        end

        def fast_start?
          @optional_rules.include?(:fast_start)
        end

        def long_endgame?
          @optional_rules.include?(:long_endgame)
        end

        def aggressive_game?
          two_player? || @optional_rules.include?(:aggressive_game)
        end

        def concessions?
          !medium_start? && !fast_start? && players.size > 2
        end

        def concession?(company)
          company.type == :concession
        end

        def init_starting_cash(players, bank)
          return if fast_start?

          cash = starting_cash
          players.each { |player| bank.spend(cash, player) }
        end

        def starting_cash
          cash = if extended_full_game?
                   medium_start? ? self.class::EXTENDED_STARTING_CASH_NO_CONCESSIONS : self.class::EXTENDED_STARTING_CASH
                 else
                   medium_start? ? self.class::STARTING_CASH_NO_CONCESSIONS : self.class::STARTING_CASH
                 end
          cash.fetch(players.size)
        end

        def init_round
          fast_start? ? new_fast_start_round : super
        end

        def round_description(name, round_number = nil)
          return @round.name if name == 'FastStart'

          super
        end

        def init_companies(players)
          companies = super
          concessions? ? companies : companies.reject { |company| concession?(company) }
        end

        def num_certs(entity)
          super - entity.companies.count do |company|
            concession?(company) || reservation_card?(company) || face_down_private?(company)
          end
        end

        def reservation_card?(company)
          company.type == :reserved_share
        end

        public :companies_sort

        def private_company?(company)
          !company_becomes_minor?(company) && !concession?(company) && !reservation_card?(company)
        end

        def face_down_private?(company)
          @face_down_privates.include?(company)
        end

        def flip_private!(company)
          return if company.closed? || face_down_private?(company)

          @face_down_privates << company
          company.revenue = 0
          remove_private!(company) if self.class::REMOVED_ON_CLOSE.include?(company.sym)
        end

        def company_status_str(company)
          statuses = []
          statuses << 'Face down' if face_down_private?(company)
          statuses << bbbt_marker_status if company == @bbbt_private && bbbt_marker_status
          statuses.join('; ') unless statuses.empty?
        end

        def player_companies_value(player)
          player.companies.reject { |company| face_down_private?(company) }.sum(&:value)
        end

        def remove_private!(company)
          return unless company

          @face_down_privates.delete(company)
          remove_private_board_items!(company)
          company.revenue = 0
          company.close! unless company.closed?
        end

        def resolve_private_state!(company)
          return if !company || company.closed? || !face_down_private?(company)
          return if private_board_items?(company)

          remove_private!(company)
        end

        def private_board_items?(company)
          case company.sym
          when 'BBE'
            !brandt_hexes.empty?
          when 'HMLC'
            !hochberg_token_hex.nil?
          when 'BBBT'
            share = @custodial_share
            (!!share && share.owner == share.corporation.ipo_owner) || !protected_corporation.nil?
          when 'WCF'
            !@wcf_placeholder.nil?
          when 'D'
            !minor_d_token_hex.nil?
          else
            false
          end
        end

        def remove_private_board_items!(company)
          case company.sym
          when 'BBE'
            hexes = brandt_hexes.dup
            hexes.each do |hex|
              clear_brandt_token!(hex)
              @log << "The #{company.name} token on #{hex.name} is removed from the game"
            end
            clear_graph unless hexes.empty?
          when 'HMLC'
            remove_hochberg_token!
          when 'BBBT'
            clear_custodial_share!
            @round.protected_corporation = nil if @round.respond_to?(:protected_corporation=)
          when 'WCF'
            remove_wcf_placeholder! if wcf_position_occupied?
          when 'D'
            remove_minor_d_token!
          end
        end

        def action_processed(action)
          super
          refresh_reserved_shares!
        end

        def init_stock_market
          G18OE::StockMarket.new(game_market, self.class::CERT_LIMIT_TYPES,
                                 multiple_buy_types: self.class::MULTIPLE_BUY_TYPES)
        end

        def ipo_name(_entity = nil)
          'Treasury'
        end

        def ipo_reserved_name(_entity = nil)
          'Reserved'
        end

        def corporation_show_individual_reserved_shares?(_corporation)
          false
        end

        def major_phase?
          return false if @corporations.any? { |corporation| corporation.type == :regional && !corporation.floated? }

          total_minors = corporations.count { |c| c.type == :minor }
          @minor_floated_regions.size >= total_minors
        end

        def can_hold_above_corp_limit?(_entity)
          true
        end

        def fulfilled_train_obligation?(entity)
          !phase.status.include?('train_obligation') || @fulfilled_train_obligation.include?(entity.id)
        end

        def fulfill_train_obligation!(entity)
          @fulfilled_train_obligation.add(entity.id)
        end

        def reserved_train?(train)
          train.name == reserved_train_name && train.from_depot? && !@depot.discarded.include?(train)
        end

        def non_starter_trains_available?
          major_phase? && @first_or_complete
        end

        def operating_order
          floated_minors_and_regionals = @minor_regional_order.select { |c| c.floated? && !insolvent?(c) }
          floated_minors_and_regionals + @corporations.select { |c| %i[major national].include?(c.type) && c.floated? }.sort
        end

        def majors_track_rights_restricted?
          @majors_track_rights_restricted
        end

        def minor_merged
          return unless @majors_track_rights_restricted

          @majors_track_rights_restricted = false
          @log << '-- Event: Majors are no longer restricted to their track rights zones --'
        end

        def hex_within_national_region?(entity, hex)
          return true if entity.type == :major && !majors_track_rights_restricted?

          region = self.class::CORPORATIONS_TRACK_RIGHTS[entity.id] || @minor_floated_regions[entity.id]
          hexes = self.class::NATIONAL_REGION_HEXES[region]
          hexes&.include?(hex.coordinates) || false
        end

        def city_in_track_rights?(entity, hex)
          return true if entity.type == :major && !majors_track_rights_restricted?

          region_for_hex(hex) == entity_track_rights_zone(entity)
        end

        def region_for_hex(hex)
          national_region_by_coordinates[hex.coordinates]
        end

        def region_available?(region)
          @minor_available_regions.key?(region)
        end

        def track_rights_cost(region)
          self.class::TRACK_RIGHTS_COST[region] || 0
        end

        def minor_track_rights_zones
          self.class::TRACK_RIGHTS_ZONES & self.class::MINOR_TRACK_RIGHTS_CHITS.keys
        end

        def track_rights_zone_name(region)
          self.class::TRACK_RIGHTS_ZONE_NAMES.fetch(region, region)
        end

        def show_map_legend?
          true
        end

        def map_legend(font_color, *_extra_colors)
          cell_style = { border: "1px solid #{font_color}", padding: '0.15rem 0.45rem' }
          header_style = cell_style.merge('font-weight': 'bold')
          header, rows = major_phase? ? limited_assets_legend_rows : track_rights_legend_rows
          [
            {
              style: {
                margin: '0.5rem 0',
                border: "1px solid #{font_color}",
                borderCollapse: 'collapse',
              },
            },
            header.map { |text| { text: text, props: { style: header_style } } },
            *rows.map { |row| row.map { |text| { text: text, props: { style: cell_style } } } },
          ]
        end

        def track_rights_legend_rows
          header = ['Track Rights Zone', 'Home Token', 'Available']
          rows = self.class::TRACK_RIGHTS_ZONES.map do |zone|
            [
              "#{track_rights_zone_name(zone)} (#{zone})",
              format_currency(track_rights_cost(zone)),
              minor_available_regions[zone].to_i.to_s,
            ]
          end
          [header, rows]
        end

        def limited_assets_legend_rows
          rows = port_authority_seas.select { |sea| port_authority_count(sea).positive? }.map do |sea|
            [port_authority_name(sea), port_authorities_left(sea).to_s]
          end
          rows << ['Pullmans', pullmans_left.to_s]
          [['Limited Asset', 'Remaining'], rows]
        end

        def claim_region!(entity, region)
          @minor_floated_regions[entity.id] = region
          @minor_available_regions[region] -= 1
          @minor_available_regions.delete(region) if @minor_available_regions[region].zero?

          return unless self.class::ASTERISKED_ZONES.include?(region)

          @minor_asterisked_selected += 1
          return unless @minor_asterisked_selected >= self.class::ASTERISKED_ZONES_CAP

          self.class::ASTERISKED_ZONES.each { |z| @minor_available_regions.delete(z) }
        end

        def home_token_locations(corporation)
          ceiling = home_token_cost_ceiling(corporation)
          return [] unless ceiling

          home_token_candidate_hexes(corporation)
            .select { |hex| track_rights_cost(region_for_hex(hex)) <= ceiling }
        end

        def home_token_cost_ceiling(corporation)
          costs = home_token_candidate_hexes(corporation).map { |hex| track_rights_cost(region_for_hex(hex)) }
          return if costs.empty?
          return corporation.cash if costs.any? { |cost| cost <= corporation.cash }

          costs.min
        end

        def pay_home_token_shortfall!(corporation, region)
          cost = track_rights_cost(region)
          shortfall = cost - corporation.cash
          return unless shortfall.positive?

          president = corporation.owner
          return declare_home_token_insolvency!(corporation, region) if president.cash < shortfall

          president.spend(shortfall, corporation)
          @log << "#{president.name} pays #{format_currency(shortfall)} of #{corporation.name}'s "\
                  "#{format_currency(cost)} #{region} track rights"
        end

        def home_token_candidate_hexes(corporation)
          available_regions = self.class::NATIONAL_REGION_HEXES.select { |key, _| @minor_available_regions.include?(key) }
          region_hexes = available_regions.values.flatten.to_h { |coordinate| [coordinate, true] }
          railroad_homes = railroad_home_hexes.to_h { |coordinate| [coordinate, true] }

          @hexes
            .select { |hex| region_hexes.key?(hex.coordinates) }
            .reject { |hex| (z = self.class::CITY_TOWN_NATIONAL_ZONE[hex.coordinates]) && !@minor_available_regions.key?(z) }
            .select { |hex| hex.tile.cities.any? { |city| city.tokenable?(corporation, free: true) } }
            .reject { |hex| metropolis_hex?(hex) }
            .reject { |hex| self.class::MINOR_EXCLUDED_HOME_CITIES.include?(hex.coordinates) }
            .reject { |hex| railroad_homes.key?(hex.coordinates) }
            .reject { |hex| minor_tokened?(hex) }
        end

        def railroad_home_hexes
          @corporations.reject { |c| c.type == :minor }.map(&:coordinates)
        end

        def minor_tokened?(hex)
          hex.tile.cities.any? { |city| city.tokens.any? { |token| token&.corporation&.type == :minor } }
        end

        def metropolis_hex?(hex)
          %w[A56 B41 C74 F87 K26 M28 M50 Q30 R55 Y14 AA82 AB51].include?(hex.coordinates)
        end

        def metropolis_tile?(tile)
          metropolis_tile_name?(tile.name.to_s)
        end

        def metropolis_tile_name?(name)
          %w[OE4 OE5 OE6 OE7 OE8 OE12 OE13 OE14 OE15 OE16 OE17
             OE18 OE26 OE27 OE28 OE29 OE30 OE37 OE38 OE39 OE40 OE41].include?(name)
        end

        def right_of_way_open?(entity, points)
          !aggressive_game? && !phase.tiles.include?(:green) && !entity.operated? && points.positive?
        end

        def home_connectable?(entity, points, laid: {}, home: entity.tokens.first&.city)
          return false unless home

          reached = {}
          unexplored_ends = home.exits.map { |exit| [home.hex, exit, 0, 0] } +
                            affordable_yellow_lay_exits(entity, home.hex, home.tile, 0, points, 0)
          until unexplored_ends.empty?
            hex, exit, points_spent, tile_lay_cost = unexplored_ends.shift
            seen = (reached[[hex.id, exit]] ||= [])
            next if seen.any? { |seen_points, seen_cost| seen_points <= points_spent && seen_cost <= tile_lay_cost }

            seen << [points_spent, tile_lay_cost]
            land_or_ferry_neighbors(hex, exit).each do |neighbor, edge|
              tile = laid[neighbor] || neighbor.tile
              paths = tile.paths.select { |path| path.exits.include?(edge) }.flat_map { |path| path.junction&.paths || [path] }
              return true if paths.any? { |path| path.nodes.any? { |node| node != home } }

              lay_exits = affordable_yellow_lay_exits(entity, neighbor, tile, points_spent, points, tile_lay_cost)
              return true if !lay_exits.empty? && !tile.city_towns.empty?

              track_ends = paths.flat_map(&:exits).map { |track_exit| [neighbor, track_exit, points_spent, tile_lay_cost] }
              unexplored_ends.concat(track_ends, lay_exits)
            end
          end
          false
        end

        def right_of_way_home_cities(corporation, cities, points)
          return cities unless right_of_way_open?(corporation, points)

          connecting = cities.select { |city| home_connectable?(corporation, points, home: city) }
          connecting.empty? ? cities : connecting
        end

        def tile_point_budget(entity)
          budget = self.class::TILE_POINT_BUDGET[entity.type] || 0
          return budget if national?(entity)

          entity.abilities.include?(@minor_g_ability) ? budget + 2 : budget
        end

        def tile_point_cost(entity, old_tile:)
          tile_point_cost_for(
            entity,
            upgrade: old_tile.color != :white,
            cities: !old_tile.cities.empty?,
            metropolis: metropolis_hex?(old_tile.hex),
            terrain_point: !terrain_point_ability(entity, old_tile).nil?
          )
        end

        def tile_point_cost_for(entity, upgrade:, cities: true, metropolis: false, terrain_point: false)
          return 1 if upgrade && !cities && entity.abilities.include?(@minor_b_ability)

          cost = upgrade ? 2 : 1
          cost *= 2 if metropolis
          terrain_point ? cost - 1 : cost
        end

        def tile_point_costs(entity)
          costs = {
            yellow: tile_point_cost_for(entity, upgrade: false),
            upgrade: tile_point_cost_for(entity, upgrade: true),
            metropolis_yellow: tile_point_cost_for(entity, upgrade: false, metropolis: true),
            metropolis_upgrade: tile_point_cost_for(entity, upgrade: true, metropolis: true),
          }
          upgrade_without_cities = tile_point_cost_for(entity, upgrade: true, cities: false)
          costs[:upgrade_without_cities] = upgrade_without_cities if upgrade_without_cities != costs[:upgrade]
          costs
        end

        def zero_point_tile_lays_available?(entity)
          !terrain_point_abilities(entity).empty?
        end

        def terrain_point_abilities(entity)
          { blue: @minor_e_ability, green: @minor_f_ability }.select do |_, ability|
            ability && entity.abilities.include?(ability) && ability_usable_this_or?(ability)
          end
        end

        def minor_h_reduction?(corporation)
          !@minor_h_ability.nil? && corporation.abilities.include?(@minor_h_ability)
        end

        def terrain_point_ability(entity, tile)
          return unless tile.color == :white

          terrain_point_abilities(entity).find do |color, _|
            terrain = color == :blue ? self.class::BLUE_TERRAIN : self.class::GREEN_TERRAIN
            tile.terrain.intersect?(terrain)
          end&.last
        end

        def after_lay_tile(entity, old_tile, tile)
          return unless tile.color == :yellow

          terrain_point_ability(entity, old_tile)&.use!
        end

        def can_buy_train_from_others?
          major_phase?
        end

        def liquidity(player, emergency: false)
          return player.cash if emergency

          super
        end

        def train_obligation_active?
          phase.status.include?('train_obligation')
        end

        def upgrade_cost(tile, hex, entity, spender, log: true)
          return 0 if national?(entity) || hex.assigned?(self.class::BRANDT_TOKEN)

          terrain_cost(tile, hex, entity, spender, log: log)
        end

        def terrain_cost(tile, hex, entity, spender, log: true)
          base_cost = tile.upgrades.sum(&:cost)
          zone_match = track_rights_zones(entity).any? do |zone|
            self.class::ZONE_DISCOUNT_ZONES.include?(zone) &&
              self.class::NATIONAL_REGION_HEXES[zone].include?(hex.coordinates)
          end

          terrain_minor = terrain_discount_minor(entity, tile)
          return base_cost if !zone_match && !terrain_minor

          multiplier = if zone_match
                         1 - (terrain_minor ? self.class::ZONE_TERRAIN_DISCOUNT_RATE : self.class::ZONE_DISCOUNT_RATE)
                       else
                         self.class::TERRAIN_COST_MULTIPLIER
                       end
          cost = (base_cost * multiplier).floor
          discount = base_cost - cost
          if log && discount.positive?
            pct = (100 - (multiplier * 100)).to_i
            source = [zone_match ? 'zone' : nil, terrain_minor&.name].compact.join('+')
            label = "#{pct}% #{source}"
            @log << "#{spender.name} receives a #{label} discount of #{format_currency(discount)}"
          end
          cost
        end

        def entity_track_rights_zone(entity)
          corp = owning_corporation(entity)
          return nil unless corp

          self.class::CORPORATIONS_TRACK_RIGHTS[corp.id] || @minor_floated_regions[corp.id]
        end

        def track_rights_zones(entity)
          corp = owning_corporation(entity)
          return [] unless corp

          merged_zones = @merged_minors.fetch(corp, []).map { |minor| @minor_floated_regions[minor.id] }
          ([entity_track_rights_zone(corp)] + merged_zones).compact.uniq
        end

        def merge_major?(major)
          @phase.available?('3') && %i[major national].include?(major.type) && major.floated? &&
            !@round.merged_majors.include?(major)
        end

        def merge_minor?(minor)
          minor.type == :minor && minor.floated? && minor.owner&.player?
        end

        def merge_eligible?(minor, major)
          return false if !merge_major?(major) || !merge_minor?(minor)
          return true if @loading

          !!(merge_share(major, minor.owner) || merge_connected?(minor, major))
        end

        def merge_minors(player, major)
          return [] unless merge_major?(major)

          president = major.president?(player)
          @corporations.select do |minor|
            (president || minor.owner == player) && merge_eligible?(minor, major)
          end
        end

        def merge_targets(player, minor)
          return [] if minor.owner != player

          @corporations.select { |major| major.president?(player) && merge_eligible?(minor, major) }
        end

        def merge_graph
          @merge_graph ||= Engine::Graph.new(self, no_blocking: true, check_tokens: true)
        end

        def merge_connected?(minor, major)
          nodes = merge_graph.connected_nodes(major)
          minor.placed_tokens.any? { |token| token.type != :pass_through && nodes.key?(token.city) }
        end

        def merge_share(major, minor_owner = nil)
          custodial = custodial_share(major)
          share = major.treasury_shares.find do |treasury_share|
            !treasury_share.president && treasury_share != custodial
          end
          return share if share
          return custodial if custodial && minor_owner && minor_owner == bbbt_owner

          @share_pool.shares_by_corporation[major].first
        end

        def abandoned_minor_price
          self.class::ABANDONED_MINOR_PRICE
        end

        def abandoned_minors
          @corporations.select { |corporation| abandoned_minor?(corporation) }
        end

        def abandoned_minor?(corporation)
          corporation.type == :minor && corporation.floated? && !corporation.owner && !insolvent?(corporation)
        end

        def corporation_show_shares?(corporation)
          return false if abandoned_minor?(corporation)

          super
        end

        def abandon_minor!(minor)
          @log << "#{minor.name} is abandoned"
          rust_swift_metropolitan_train!(minor) if minor.trains.include?(@swift_metropolitan_train)
          minor.trains.reject { |train| minor_m_pullman?(train) }.each { |train| @depot.reclaim_train(train) }
          minor.placed_tokens.each { |token| remove_token_from_play!(token) }
          return_minor_d_token!(minor)
          minor.spend(minor.cash, @bank) if minor.cash.positive?
          @share_pool.transfer_shares(minor.presidents_share.to_bundle, minor.ipo_owner, allow_president_change: false)
          minor.presidents_share.buyable = false
          minor.owner = nil
          @minor_regional_order.delete(minor)
          clear_graph
        end

        def merge_offer_majors(minor)
          owner = minor.owner
          @players.rotate(@players.index(owner) + 1).reject { |player| player == owner }.flat_map do |player|
            @corporations.select do |corporation|
              corporation.type == :major &&
                corporation.floated? &&
                corporation.president?(player) &&
                mergeable_treasury_share?(corporation, owner) &&
                !@round.merged_majors.include?(corporation)
            end
          end
        end

        def minor_m_pullman?(train)
          train.equal?(@minor_m_pullman)
        end

        def add_minor_charter!(minor, major)
          @merged_minors[major] << minor
          @share_pool.transfer_shares(minor.presidents_share.to_bundle, major)
          unless minor.trains.empty?
            trains = transfer(:trains, minor, major)
            @log << "#{major.name} takes #{trains.map(&:name).join(', ')} from #{minor.name}"
          end
          pullmans = major.trains.select { |train| pullman?(train) }
          discard_pullman!(major, pullmans.find { |train| !minor_m_pullman?(train) }) if pullmans.size > 1
          return unless major.type == :major

          pay_minor_a_bonus!(minor, major) if minor.id == 'A'
          @minor_charter_assets[minor] = { abilities: minor.abilities.dup, companies: minor.companies.dup }
          minor.abilities.dup.each do |ability|
            minor.remove_ability(ability)
            major.add_ability(ability)
          end
          minor.companies.dup.each do |company|
            minor.companies.delete(company)
            company.owner = major
            major.companies << company
          end
        end

        def pay_minor_a_bonus!(minor, major)
          ability = minor.abilities.first
          return if !ability || ability.used?

          amount = major.share_price.price
          @bank.spend(amount, major)
          ability.use!
          @log << "#{major.name} receives #{format_currency(amount)} from the bank for #{minor.name}"
        end

        def num_trains(train)
          return super unless extended_full_game?

          case train[:name]
          when reserved_train_name
            @corporations.count { |corporation| %i[minor regional].include?(corporation.type) }
          when self.class::PULLMAN
            extended_pullman_count
          else
            self.class::EXTENDED_TRAIN_COUNTS[train[:name]] || super
          end
        end

        def rust(train)
          owner = train.owner
          if owner&.corporation? && national?(owner)
            train.rusted = true
            return
          end

          @rusted_at_phase_change[owner] << train if owner&.corporation?
          train.rusted = true
          @depot.reclaim_train(train)
        end

        def ability_usable?(ability)
          return false if ability.type == :choose_ability &&
                          ability.owner == swift_metropolitan_private &&
                          !rusted_swift_metropolitan_train

          super
        end

        def rusted_swift_metropolitan_train
          @depot.rusted_trains.find { |train| train.name == reserved_train_name }
        end

        def acquire_swift_metropolitan_train!(corporation)
          train = rusted_swift_metropolitan_train
          raise GameError, 'No rusted 2+2 remains in the Locomotive Works' unless train

          buy_train(corporation, train, :free)
          train.rusted = false
          train.operated = false
          train.extra = true
          train.buyable = false
          @swift_metropolitan_train = train
          @log << "#{corporation.name} acquires an extra #{train.name} from the Swift Metropolitan Line"
        end

        def remove_swift_metropolitan_marker!
          @swift_metropolitan_train.extra = false
          @swift_metropolitan_train.buyable = true
          @swift_metropolitan_train = nil
        end

        def rust_swift_metropolitan_train!(minor)
          @swift_metropolitan_train.rusted = true
          @log << "#{minor.name}'s #{@swift_metropolitan_train.name} goes to the Locomotive Works"
          remove_swift_metropolitan_marker!
        end

        def rust?(train, purchased_train)
          return false if extra_train?(train)

          super
        end

        def discountable_trains_for(corporation)
          national?(corporation) ? national_train_exchanges(corporation) : super
        end

        def discard_discount(train, price)
          return 0 if train.rusted

          super
        end

        def pullman?(train)
          train.name == self.class::PULLMAN
        end

        def pullman_suffix
          self.class::PULLMAN
        end

        def pullmans_left
          @depot.trains.count { |train| pullman?(train) && train.owner == @depot }
        end

        def standard_pullman_count
          game_trains.find { |train| train[:name] == self.class::PULLMAN }[:num]
        end

        def extended_pullman_count
          standard_pullman_count + self.class::EXTENDED_ADDITIONAL_PULLMANS
        end

        def pullman(corporation)
          corporation.trains.find { |train| pullman?(train) }
        end

        def discard_pullman!(corporation, train = pullman(corporation))
          return unless train

          if minor_m_pullman?(train)
            minor = minor_m
            corporation.trains.delete(train)
            train.owner = minor
            minor.trains << train
            @crowded_corps = nil
            @log << "#{minor.name}'s Pullman returns to #{minor.name}'s charter"
          else
            @depot.reclaim_train(train)
            @log << "#{corporation.name} discards its Pullman to the Open Market"
          end
        end

        def trainless?(corporation)
          corporation.trains.all? { |train| extra_train?(train) }
        end

        def route_trains(entity)
          super.reject { |train| pullman?(train) }
        end

        def pullman_bonus_per_level
          self.class::PULLMAN_BONUS_PER_LEVEL
        end

        def pullman_royalty
          self.class::PULLMAN_ROYALTY
        end

        def pullman_transfer_price
          self.class::PULLMAN_TRANSFER_PRICE
        end

        def pay_pullman_royalty!
          holder = minor_m_holder
          return unless holder

          @bank.spend(pullman_royalty, holder)
          @log << "#{holder.name} receives #{format_currency(pullman_royalty)} Pullman royalty"
        end

        def minor_m
          corporation_by_id('M')
        end

        def minor_m_holder
          m = minor_m
          return unless m

          merged_into = @merged_minors.find { |_major, minors| minors.include?(m) }&.first
          return merged_into if merged_into

          m if m.floated? && m.owner
        end

        def event_national_formation!
          start_national_formation!(@round.current_operator&.owner) if @round.operating?
          finish_national_formation! unless national_formation_player
        end

        def event_pullmans_available!
          @replaced_2_plus_2s_pending_removal = true

          holder = minor_m_holder || minor_m
          return unless holder

          pullman_card = @depot.upcoming.find { |train| pullman?(train) }
          return unless pullman_card

          buy_train(holder, pullman_card, :free)
          pullman_card.buyable = false
          @minor_m_pullman = pullman_card
          @log << "#{holder.name} receives a free Pullman"
        end

        def remove_2_plus_2s_replaced_by_pullmans!
          return if !extended_full_game? || !@replaced_2_plus_2s_pending_removal

          @replaced_2_plus_2s_pending_removal = false
          rusted_2_plus_2s = @depot.rusted_trains.select { |train| train.sym == reserved_train_name }
          rusted_2_plus_2s.last(self.class::EXTENDED_ADDITIONAL_PULLMANS).each do |train|
            remove_train(train)
            train.owner = nil
          end
        end

        def level8_train_available?
          @level_8_available || false
        end

        def level_7_train_name
          self.class::LEVEL_7_TRAIN
        end

        def game_trains
          with_unlimited_level_7_event(super)
        end

        def with_unlimited_level_7_event(trains)
          trains.map do |train|
            next train unless train[:name] == level_7_train_name

            train.merge(events: [*train[:events], { 'type' => 'unlimited_level_7s_available', 'when' => num_trains(train) }])
          end
        end

        def event_unlimited_level_7s_available!
          definition = game_trains.find { |train| train[:name] == level_7_train_name }
          index = @depot.trains.count { |train| train.sym == level_7_train_name }
          train = self.class::TRAIN_CLASS.new(**definition.except(:variants, :events, :num), unlimited: true, index: index)
          @depot.insert_train(train)
          update_trains_cache
          @log << '-- Event: Unlimited 7+7 trains are now available --'
        end

        def event_level_8_available!
          @level_8_available = true
          @log << '-- Event: Level 8 trains are now available --'
        end

        def event_remainder_cash_added!
          return if @remainder_cash_added

          @remainder_cash_added = true
          remainder = self.class::REMAINDER_CASH
          @bank.add_cash(remainder)
          @log << "-- Event: #{format_currency(remainder)} remainder cash added to bank --"
        end

        # UP movement at end of SR: only for majors and nationals that are fully player-held
        def sold_out_increase?(corporation)
          %i[major national].include?(corporation.type)
        end

        def finish_bbbt_protection!
          return unless @round.respond_to?(:protected_corporation)
          return unless @round.protected_corporation

          @round.protected_corporation = nil
          resolve_private_state!(@bbbt_private) if @bbbt_private
        end

        def event_consolidation_triggered!
          @consolidation_triggered = true
          @log << '-- Event: Consolidation phase triggered --'
        end

        def consolidation_round_finished!
          close_unowned_insolvents!
          @consolidation_complete = true
        end

        def next_round!
          finish_bbbt_protection!
          @round =
            case @round
            when Engine::Round::Operating
              @first_or_complete = true # Rule 8.3/11.6: level 3+ trains unblocked after first OR
              if @round.round_num < @operating_rounds
                or_round_finished
                new_operating_round(@round.round_num + 1)
              elsif @consolidation_triggered && !@consolidation_complete
                @turn += 1
                or_round_finished
                or_set_finished
                @log << '-- Consolidation Phase --'
                new_consolidation_round
              else
                @turn += 1
                or_round_finished
                or_set_finished
                new_stock_round
              end
            when Engine::Round::Auction
              init_round_finished
              reorder_players(silent: concessions.any?)
              concessions.any? ? new_concession_round : new_stock_round
            when Round::G18OE::Concession
              reorder_players_after_concessions!
              new_stock_round
            when Round::G18OE::FastStart
              new_stock_round
            when Engine::Round::Stock
              shares = @reserved_shares
              @reserved_shares = []
              refresh_reserved_shares!(shares)
              remove_major_par_markers!
              @operating_rounds = @turn == @final_turn ? final_operating_rounds : @phase.operating_rounds
              reorder_players
              new_operating_round
            else
              super
            end
        end

        def after_phase_change(name)
          super
          return unless name == self.class::PHASES.last[:name]

          @final_set_extended = @round.is_a?(Engine::Round::Operating) && final_or_in_set?(@round)
        end

        def final_operating_rounds
          @final_set_extended ? self.class::EXTENDED_FINAL_OPERATING_ROUNDS : super
        end

        def abbreviated_operating_round?(round_num = @round.round_num)
          !long_endgame? && @turn == @final_turn && round_num == @operating_rounds
        end

        def repeat_last_revenue?(entity)
          return false unless entity.corporation?
          return false unless abbreviated_operating_round?
          return false unless (info = last_revenue_info(entity))

          info.trains == entity.trains.reject { |train| pullman?(train) }
        end

        def last_revenue_info(entity)
          entity.operating_history[[@turn, @round.round_num - 1]]
        end

        def major_max_ownership_percent
          @players.size == 2 ? self.class::TWO_PLAYER_MAX_OWNERSHIP_PERCENT : self.class::MAJOR_MAX_OWNERSHIP_PERCENT
        end

        def place_major_par_marker!(corporation)
          corporation.max_ownership_percent = major_max_ownership_percent
          corporation.always_market_price = false
        end

        def remove_major_par_markers!
          @corporations.each { |c| c.always_market_price = true if c.type == :major }
        end

        def market_corporations(price)
          super.reject { |c| c.type == :regional }
        end

        def market_types(price)
          super - [:par]
        end

        def market_par_rows
          parred = @corporations.select { |c| par_marker?(c) }
          [@stock_market.par_prices, @stock_market.share_prices_with_types([:convert_range])].map do |prices|
            prices.sort_by(&:price).map { |price| [price, parred.select { |c| c.par_price == price }] }
          end
        end

        def sell_movement(corporation = nil)
          return :none if corporation && @round&.stock? && protected_share_value?(corporation)

          super
        end

        def regionals_in_play
          @corporations.count { |corporation| corporation.type == :regional && corporation.ipoed }
        end

        def max_floated_regionals
          return self.class::MAX_FLOATED_REGIONALS unless extended_full_game?

          @max_floated_regionals ||= game_corporations.count { |corporation| corporation[:type] == 'regional' }
        end

        def min_remaining_regionals
          self.class::MIN_REMAINING_REGIONALS
        end

        def removable_regional?(corporation)
          return false if extended_full_game? || corporation.type != :regional || corporation.ipoed
          return false unless @corporations.count { |c| c.type == :regional } > min_remaining_regionals

          !@removed_regional_zones.include?(self.class::CORPORATIONS_TRACK_RIGHTS[corporation.id])
        end

        def remove_regional!(corporation, stock_action: true)
          @removed_regional_zones << self.class::CORPORATIONS_TRACK_RIGHTS[corporation.id] if stock_action
          close_corporation(corporation)
          @removed_regionals << corporation
        end

        def parred_regional?(corporation)
          corporation.type == :regional && corporation.ipoed && !corporation.floated?
        end

        def reserved_shares?
          !aggressive_game?
        end

        def reserved_share(corporation)
          return unless corporation.type == :regional

          @reserved_shares.find { |share| share.corporation == corporation && share.owner == corporation.ipo_owner }
        end

        def can_reserve_regional?(player, corporation)
          reserved_shares? &&
            @turn == 1 &&
            corporation.type == :regional &&
            corporation.president?(player) &&
            @reserved_shares.none? { |share| share.corporation.owner == player } &&
            corporation.ipo_shares.count { |share| !share.president } == 2
        end

        def unreserved_treasury_share(corporation)
          corporation.treasury_shares.reject do |share|
            share.president || share == reserved_share(corporation) || share == custodial_share(corporation)
          end.last
        end

        def reserve_share!(corporation)
          share = unreserved_treasury_share(corporation)
          @reserved_shares << share
          refresh_reserved_shares!([share])
          add_reservation_card!(share)
        end

        def add_reservation_card!(share)
          corporation = share.corporation
          player = corporation.owner
          card = Company.new(
            sym: "#{corporation.id}-R",
            name: "#{corporation.id} Reserved Share",
            value: 0,
            revenue: 0,
            type: :reserved_share,
            desc: "One of #{corporation.id}'s #{share.percent}% treasury shares is reserved for #{player.name} until "\
                  "the second SR. No one else may buy it; #{player.name} may buy it once it is #{corporation.id}'s "\
                  'last secondary share.',
            abilities: [{ type: 'no_buy' }],
          )
          card.owner = player
          player.companies << card
          @companies << card
          update_cache(:companies)
          @reservation_cards[share] = card
        end

        def close_released_reservation_cards!
          @reservation_cards.each do |share, card|
            card.close! if !card.closed? && reserved_share(share.corporation) != share
          end
        end

        def reserved_for?(player, share)
          corporation = share.corporation
          (reserved_share(corporation) == share && corporation.owner == player) ||
            (custodial_share(corporation) == share && bbbt_owner == player)
        end

        def reserved_share_buyable?(player, bundle)
          share = bundle.shares.first
          bundle.shares.one? &&
            reserved_for?(player, share) &&
            share.corporation.treasury_shares.reject(&:president) == [share]
        end

        def set_aside_shares
          [*@reserved_shares, @custodial_share].compact
        end

        def refresh_reserved_shares!(shares = set_aside_shares)
          shares.each do |share|
            corporation = share.corporation
            share.buyable = reserved_share(corporation) != share && custodial_share(corporation) != share
          end
          close_released_reservation_cards!
        end

        def status_str(corporation)
          "Share reserved by #{corporation.owner.name}" if reserved_share(corporation)
        end

        def status_array(corporation)
          lines = []
          lines << [track_rights_status(corporation)] if corporation.type == :regional
          lines << ["Custodianship: #{bbbt_owner.name}"] if custodial_share(corporation) && bbbt_owner
          lines << ['Share value protected (BBBT)'] if protected_share_value?(corporation)
          if national?(corporation)
            lines << ["National (#{entity_track_rights_zone(corporation)})"]
            lines << [national_capacity_text(corporation)]
          end
          lines << ['Orient Express marker'] if orient_express_marker?(corporation)
          port_authorities(corporation).each { |sea| lines << [port_authority_name(sea)] }
          insolvent_line = insolvency_status_line(corporation)
          lines << insolvent_line if insolvent_line
          lines unless lines.empty?
        end

        def track_rights_status(corporation)
          zone = entity_track_rights_zone(corporation)
          return "Track rights: #{zone}" if corporation.floated?

          "Track rights: #{zone} (#{format_currency(track_rights_cost(zone))})"
        end

        def port_authority_cost
          self.class::PORT_AUTHORITY_COST
        end

        def port_authority_count(sea)
          self.class::PORT_AUTHORITIES[sea]
        end

        def port_authority_reduction
          self.class::PORT_AUTHORITY_REDUCTION
        end

        def port_authority_limit
          self.class::PORT_AUTHORITY_LIMIT
        end

        def port_authority_seas
          self.class::PORT_AUTHORITIES.keys
        end

        def port_authority_sea_name(sea)
          self.class::PORT_AUTHORITY_NAMES[sea]
        end

        def port_authority_name(sea)
          "#{port_authority_sea_name(sea)} port authority"
        end

        def port_authorities(corporation)
          @port_authorities.fetch(corporation, [])
        end

        def port_authorities_left(sea)
          port_authority_count(sea) - @port_authorities.values.count { |seas| seas.include?(sea) } -
            @removed_port_authorities[sea]
        end

        def timeline
          left = port_authority_seas.map { |sea| "#{port_authority_sea_name(sea)} #{port_authorities_left(sea)}" }
          ["Port authorities left: #{left.join(', ')}"]
        end

        def can_buy_port_authority?(corporation, sea)
          corporation.type == :major &&
            port_authorities(corporation).size < port_authority_limit &&
            !port_authorities(corporation).include?(sea) &&
            port_authorities_left(sea).positive? &&
            corporation.cash >= port_authority_cost
        end

        def buy_port_authority!(corporation, sea)
          @log << "#{corporation.name} buys a #{port_authority_name(sea)} for #{format_currency(port_authority_cost)}"
          corporation.spend(port_authority_cost, @bank)
          @port_authorities[corporation] << sea
          clear_graph_for_entity(corporation)
        end

        def port_authority_sales(buyer)
          return [] if !buyer.corporation? || buyer.type != :major
          return [] if port_authorities(buyer).size >= port_authority_limit
          return [] if buyer.cash < port_authority_cost

          sales = []
          corporations.each do |seller|
            next if seller == buyer || seller.type != :major

            port_authorities(seller).each do |sea|
              sales << [seller, sea] unless port_authorities(buyer).include?(sea)
            end
          end
          sales
        end

        def port_authority_sale_key(seller, sea)
          "#{seller.id}:#{sea}"
        end

        def transfer_port_authority!(buyer, seller, sea)
          price = format_currency(port_authority_cost)
          @log << "#{buyer.name} buys a #{port_authority_name(sea)} from #{seller.name} for #{price}"
          buyer.spend(port_authority_cost, seller)
          @port_authorities[seller].delete(sea)
          @port_authorities[buyer] << sea
          clear_graph_for_entity(buyer)
        end

        def port_authority_sale(buyer, choice)
          port_authority_sales(buyer).find { |seller, sea| port_authority_sale_key(seller, sea) == choice }
        end

        def consenter_for_choice(entity, choice, _label)
          sale = port_authority_sale(entity, choice)
          return super unless sale

          seller_owner = sale.first.owner
          seller_owner if seller_owner != entity.owner
        end

        def consenter_for_lay_tile(entity, hex, _tile)
          return unless hex.tile.color == :white
          return unless (home_token = hex.tile.cities.flat_map(&:tokens).find { |t| t && t == t.corporation.tokens.first })

          president = home_token.corporation.owner
          return if !president || president == entity.player

          president
        end

        def orient_express_marker?(corporation)
          @orient_express_markers.include?(corporation)
        end

        def place_orient_express_marker!(corporation)
          @orient_express_markers << corporation unless orient_express_marker?(corporation)
        end

        def float_corporation(corporation)
          super
          return unless corporation.type == :regional

          pay_track_rights_cost!(corporation)
        end

        def new_fast_start_round
          Round::G18OE::FastStart.new(self, [G18OE::Step::FastStartCapital])
        end

        def new_concession_round
          @log << '-- Concession RR Phase --'
          Round::G18OE::Concession.new(self, [
            G18OE::Step::HomeToken,
            G18OE::Step::Concession,
          ])
        end

        def reorder_players_after_concessions!
          @players.rotate!(@players.index(@round.entities.last) + 1)
          @log << "#{@players.first.name} has priority deal"
        end

        def new_consolidation_round
          @merge_graph&.clear
          Round::G18OE::Consolidation.new(self, [
            Engine::Step::DiscardTrain,
            G18OE::Step::MergeToken,
            G18OE::Step::MergeDiscardTrain,
            G18OE::Step::MergeMinor,
            G18OE::Step::MergeOffer,
            G18OE::Step::BBBTAbility,
            G18OE::Step::BBBTResponse,
            G18OE::Step::Consolidate,
          ])
        end

        def upgrades_to_correct_label?(from, to)
          return true if from.label == to.label
          return false if from.label && !to.label

          case from.hex.coordinates
          when 'K26', 'Y14', 'R55'
            to.label.to_s.include?('A')
          when 'M50'
            to.label.to_s.include?('B')
          when 'AA82'
            to.label.to_s.include?('C')
          when 'AB51'
            to.label.to_s.include?('N')
          when 'Q30'
            to.label.to_s.include?('P')
          when 'C74'
            to.label.to_s.include?('S')
          end
        end

        def out_of_play_edge?(_hex, _edge)
          false
        end

        def legal_tile_rotation?(_entity, hex, tile)
          return false unless super
          return true unless %i[brown gray].include?(tile.color)

          old_tile = hex.tile
          requires_all_exits = !old_tile.double_towns.empty? || old_tile.label.to_s == 'Y' ||
                               (tile.color == :gray && !old_tile.cities.empty? && !old_tile.label)
          !requires_all_exits || (hex.neighbors.keys - tile.exits).empty?
        end

        def company_becomes_minor?(company)
          corp = @corporations.find { |c| c.name == company.sym }
          return false unless corp

          corp.type == :minor
        end

        def form_button_text(_entity)
          'Float'
        end

        def token_transfer_fees
          self.class::TOKEN_TRANSFER_FEES
        end

        def token_transfer_fee(city)
          hex = city.hex
          return token_transfer_fees[:metropolis] if metropolis_hex?(hex)

          token_transfer_fees[hex.tile.label.to_s == 'Y' ? :grand : :normal]
        end

        def transferable_token?(buyer, token)
          return false if !token.used || !token.city || token.type != :normal

          seller = token.corporation
          return false if buyer.type != :major || seller.type != :major
          return false if seller == buyer || seller.owner != buyer.owner || token == seller.tokens.first

          hex = token.city.hex
          hex.tile.cities.none? { |city| city.tokened_by?(buyer) } && city_in_track_rights?(buyer, hex)
        end

        def transfer_token!(buyer, new_token, old_token, fee)
          seller = old_token.corporation
          city = old_token.city
          extra_slot = city.extra_tokens.include?(old_token)
          slot = city.tokens.index(old_token)
          old_token.remove!
          new_token.place(city, extra: extra_slot)
          extra_slot ? city.extra_tokens << new_token : city.tokens[slot] = new_token
          buyer.spend(new_token.price, @bank)
          buyer.spend(fee, seller)
          return_token_to_charter!(seller, old_token)
          clear_graph_for_entity(buyer)
          hex = city.hex
          @log << "#{buyer.name} buys #{seller.name}'s token in #{hex.location_name} (#{hex.name}) for "\
                  "#{format_currency(new_token.price)} (bank) + #{format_currency(fee)} (#{seller.name})"
        end

        def return_token_to_charter!(seller, returned)
          placed = seller.tokens.select { |token| token.used && token != seller.tokens.first }
          highest = placed.max_by(&:price)
          return if highest.nil? || highest.price <= returned.price

          highest.price, returned.price = returned.price, highest.price
        end

        def pay_track_rights_cost!(corporation)
          cost = track_rights_cost(entity_track_rights_zone(corporation))
          return unless cost.positive?

          corporation.spend(cost, @bank)
          @log << "#{corporation.name} pays #{format_currency(cost)} for track rights"
        end

        def add_new_share(share)
          owner = share.owner
          corporation = share.corporation
          corporation.share_holders[owner] += share.percent if owner
          owner.shares_by_corporation[corporation] << share
          @_shares[share.id] = share
        end

        def issuable_shares(entity)
          return [] if !entity.corporation? || entity.type != :major

          shares = entity.treasury_shares
          if (custodial = custodial_share(entity))
            shares = shares.reject { |share| share == custodial }
          end
          bundles_for_corporation(entity, entity, shares: shares)
            .select { |bundle| @share_pool.fit_in_bank?(bundle) }
        end

        def redeemable_shares(entity)
          return [] if !entity.corporation? || entity.type != :major

          bundles_for_corporation(@share_pool, entity)
            .reject { |bundle| entity.cash < bundle.price }
        end

        def value_for_dumpable(player, corporation)
          return 0 if corporation.type == :regional

          super
        end

        def stock_round
          @merge_graph&.clear
          Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            G18OE::Step::HomeToken,
            G18OE::Step::MergeToken,
            G18OE::Step::MergeDiscardTrain,
            G18OE::Step::MergeMinor,
            G18OE::Step::ReserveShare,
            G18OE::Step::BBBTAbility,
            G18OE::Step::BBBTResponse,
            G18OE::Step::BuySellParShares,
          ])
        end

        def new_auction_round
          Round::Auction.new(self, [
            G18OE::Step::WaterfallAuction,
          ])
        end

        def new_operating_round(round_num = 1)
          clear_graph unless brandt_hexes.empty?
          super
        end

        def operating_round(round_num)
          Round::G18OE::Operating.new(self, [
            G18OE::Step::BBBTAbility,
            G18OE::Step::SpecialChoose,
            G18OE::Step::ChooseOperatingPosition,
            G18OE::Step::BuyPortAuthority,
            Engine::Step::Exchange,
            G18OE::Step::FormNational,
            Engine::Step::DiscardTrain,
            G18OE::Step::HomeToken,
            G18OE::Step::Assign,
            G18OE::Step::SpecialTrack,
            G18OE::Step::Track,
            G18OE::Step::SpecialToken,
            G18OE::Step::Token,
            G18OE::Step::Route,
            G18OE::Step::Dividend,
            G18OE::Step::OrientExpressBonus,
            G18OE::Step::TransferTokens,
            G18OE::Step::BuyTrain,
            G18OE::Step::NationalBuyTrains,
            G18OE::Step::IssueShares,
          ], round_num: round_num)
        end

        def token_owner(entity)
          return @round.current_operator if entity&.company? && entity.owner&.player? && @round.operating?

          super
        end

        def cross_water_tile_fee(corporation, hex, tile)
          return 0 if national?(corporation)

          (@graph.sea_connectivity(corporation).tile_cost(hex, tile) || 0) * self.class::TILE_FEE_PER_WATER_DISTANCE
        end

        def cross_water_token_fee(corporation, city)
          (@graph.sea_connectivity(corporation).city_cost(city) || 0) * self.class::TOKEN_FEE_PER_WATER_DISTANCE
        end

        def init_graph
          G18OE::Graph.new(self)
        end

        def token_graph_for_entity(entity)
          return @graph if pass_through_cities(entity).empty?

          @token_graph ||= G18OE::Graph.new(self, check_tokens: true)
        end

        def can_run_route?(entity)
          graph = token_graph_for_entity(entity)
          graph.route_info(entity)&.dig(:route_available) || graph.sea_route_available?(entity)
        end

        def clear_graph
          super
          @token_graph&.clear
        end

        def clear_graph_for_entity(_entity)
          clear_graph
        end

        def check_other(route)
          super
          check_brandt_exclusive!(route)

          unpriced_stop = counted_stops(route).find do |stop|
            stop.tile.color == :red && stop.route_base_revenue(route.phase, route.train).zero?
          end
          raise GameError, "#{location_name(unpriced_stop.hex.id)} is not a valid stop in this phase" if unpriced_stop

          if counted_stops(route).size < 2 && !route.connection_data.empty? && !route.train.local?
            raise RouteTooShort, 'Route must have at least 2 stops'
          end

          hexes = route.visited_stops.reject(&:town?).map(&:hex)
          raise GameError, 'Route visits same city hex twice' if hexes.size != hexes.uniq.size

          check_sea_crossing_separation(route)
          check_sea_track_reuse(route)
          return unless combined_train?(route.train)

          raise GameError, 'Combined trains may only run an Orient Express route' unless orient_express_run?(route)
        end

        def double_head_candidates(corporation)
          return [] if !corporation.corporation? || corporation.type != :major
          return [] if corporation.trains.any? { |train| combined_train?(train) }

          corporation.trains.reject { |train| train.operated || !train.rusts_on || extra_train?(train) }
        end

        def combined_train?(train)
          @round.respond_to?(:combined_trains) && @round.combined_trains.key?(train)
        end

        def distance(train)
          [train.distance[1]['pay'], train.distance[0]['pay']]
        end

        def orient_express_origin_hexes
          @orient_express_origin_hexes ||=
            location_hexes(self.class::ORIENT_EXPRESS_ORIGINS)
        end

        def orient_express_destination_hexes
          @orient_express_destination_hexes ||= location_hexes(self.class::ORIENT_EXPRESS_DESTINATIONS)
        end

        def orient_express_end_hexes
          @orient_express_end_hexes ||= orient_express_origin_hexes + orient_express_destination_hexes
        end

        def orient_express_reachable?(corporation)
          reachable = token_graph_for_entity(corporation).reachable_hexes(corporation).keys
          reachable.intersect?(orient_express_origin_hexes) && reachable.intersect?(orient_express_destination_hexes)
        end

        def orient_express_run?(route)
          return false unless route.corporation&.type == :major

          visited = counted_stops(route).map(&:hex)
          visited.intersect?(orient_express_destination_hexes) && visited.intersect?(orient_express_origin_hexes) &&
            orient_express_run_includes_land_track?(route)
        end

        def orient_express_run_includes_land_track?(route)
          end_hexes = orient_express_end_hexes
          route.chains.any? do |chain|
            chain[:paths].any? { |path| !ferry_track?(path) && !end_hexes.include?(path.hex) }
          end
        end

        def orient_express_route(routes)
          routes.find { |route| orient_express_run?(route) }
        end

        def orient_express_train_revenue(routes)
          routes.select { |route| orient_express_run?(route) }.map do |route|
            bonus = orient_express_bonus_route?(route) ? 0 : self.class::ORIENT_EXPRESS_BONUS[route.phase.name]
            route.revenue + bonus
          end.max
        end

        def revenue_for(route, stops)
          revenue = super - one_plus_one_marker_undoubled_revenue(route, stops)
          revenue += self.class::ORIENT_EXPRESS_BONUS[route.phase.name] if orient_express_bonus_route?(route)
          revenue + pullman_bonus(route) + minor_d_bonus(route) + hochberg_bonus(route, stops)
        end

        def minor_d_private
          company_by_id('D')
        end

        def minor_d_city?(hex)
          !hex.tile.cities.empty? && hex.tile.color != :red && !metropolis_hex?(hex)
        end

        def minor_d_token_placeable?(entity)
          minor_d_private&.owner == entity && !abilities(minor_d_private, :assign_hexes, time: 'any').nil?
        end

        def track_token_placeable?(entity)
          minor_d_token_placeable?(entity) || hochberg_token_placeable?(entity)
        end

        def wien_sudbahnhof_private
          company_by_id('WS')
        end

        def white_cliffs_ferry_private
          company_by_id('WCF')
        end

        def swift_metropolitan_private
          company_by_id('SML')
        end

        def hochberg_private
          company_by_id(self.class::HOCHBERG_TOKEN)
        end

        def hochberg_token_placeable?(corporation)
          company = hochberg_private
          return false if !corporation || !company || !company.owner&.player? || national?(corporation)
          return false unless corporation.owner == company.owner

          !abilities(company, :assign_hexes, time: 'any').nil?
        end

        def brandt_private
          company_by_id(self.class::BRANDT_TOKEN)
        end

        def brandt_token_placeable?(corporation)
          company = brandt_private
          return false if !corporation || !company || !company.owner&.player?
          return false unless corporation.owner == company.owner

          !abilities(company, :tile_lay, time: 'owning_player_track').nil?
        end

        def brandt_hex?(hex)
          hex.tile.color == :white &&
            hex.original_tile.terrain.intersect?(self.class::GREEN_TERRAIN) &&
            !hex.assigned?(self.class::BRANDT_TOKEN)
        end

        def brandt_blocked?(corporation, hex)
          hex.assigned?(self.class::BRANDT_TOKEN) && corporation.owner != brandt_private.owner
        end

        def brandt_paths
          brandt_hexes.each_with_object({}) { |hex, paths| hex.tile.paths.each { |path| paths[path] = true } }
        end

        def graph_skip_paths(corporation)
          skip_paths = super || {}
          brandt_hexes.each do |hex|
            hex.tile.paths.each { |path| skip_paths[path] = true } if brandt_blocked?(corporation, hex)
          end
          skip_paths.empty? ? nil : skip_paths
        end

        def after_buy_company(player, company, price)
          super
          clear_graph if company == brandt_private
        end

        def check_brandt_exclusive!(route)
          hex = route.paths.map(&:hex).find { |h| brandt_blocked?(route.corporation, h) }
          return unless hex

          owner = brandt_private.owner
          raise GameError, "#{hex.name} is reserved for #{owner.name}'s railroads (Brandt & Brandau)"
        end

        def place_brandt_token!(hex)
          company = brandt_private
          hex.assign!(self.class::BRANDT_TOKEN)
          @brandt_hexes << hex
          copy_brandt_terrain!(hex.original_tile, hex.tile)
          flip_private!(company) if company.abilities.empty? && !face_down_private?(company)
          clear_graph
          @log << "#{company.owner.name} places a Brandt & Brandau token in #{hex.name}"
        end

        def clear_brandt_token!(hex)
          hex.remove_assignment!(self.class::BRANDT_TOKEN)
          @brandt_hexes.delete(hex)
          hex.tile.upgrades = []
        end

        def copy_brandt_terrain!(from_tile, to_tile)
          to_tile.upgrades = from_tile.upgrades.map do |upgrade|
            copy = Engine::Part::Upgrade.new(upgrade.cost, upgrade.terrains, upgrade.size, loc: upgrade.loc)
            copy.tile = to_tile
            copy
          end
        end

        def brandt_removal_cost(corporation, hex, log: false)
          return 0 if national?(corporation)

          terrain_cost(hex.original_tile, hex, corporation, corporation, log: log)
        end

        def brandt_removal_points(hex)
          metropolis_hex?(hex) ? 2 : 1
        end

        def remove_brandt_token!(corporation, hex)
          company = brandt_private
          cost = brandt_removal_cost(corporation, hex, log: true)
          corporation.spend(cost, bank) if cost.positive?
          clear_brandt_token!(hex)
          @log << "#{corporation.name} removes the Brandt & Brandau token from #{hex.name}" \
                  "#{" for #{format_currency(cost)}" if cost.positive?}"
          remove_private!(company) if face_down_private?(company) && brandt_hexes.empty?
          clear_graph
        end

        def hochberg_town
          hochberg_token_hex&.tile&.towns&.first
        end

        def hochberg_hex?(hex)
          return false if hochberg_token_hex
          return false unless hex.original_tile.upgrades.any? do |upgrade|
            upgrade.cost >= self.class::HOCHBERG_MIN_TERRAIN_COST && upgrade.terrains.intersect?(self.class::GREEN_TERRAIN)
          end

          tile = hex.tile
          return false if !tile.cities.empty? || !tile.offboards.empty? || !tile.double_towns.empty?
          return false if tile.towns.size > 1
          return true if !tile.towns.empty? || tile.exits.empty?

          !hochberg_town_tile(tile).nil?
        end

        def place_hochberg_token!(hex)
          @hochberg_token_hex = hex
          @hochberg_original_tile = nil
          @hochberg_replacement_tile = nil
          @hochberg_added_town = nil
          tile = hex.tile
          if tile.towns.one?
            zero_hochberg_town!(tile)
          elsif tile.exits.empty?
            town = Engine::Part::Town.new('0')
            town.tile = tile
            tile.towns << town
            tile.city_towns << town
            @hochberg_added_town = town
          else
            replacement, turn = hochberg_town_tile(tile)
            @hochberg_original_tile = tile
            @hochberg_replacement_tile = replacement
            replacement.rotate!(turn)
            update_tile_lists(replacement, tile)
            hex.lay(replacement)
          end
          hex.assign!(self.class::HOCHBERG_TOKEN)
          abilities(hochberg_private, :assign_hexes, time: 'any').use!
          flip_private!(hochberg_private) unless face_down_private?(hochberg_private)
          clear_graph
          @log << "#{hochberg_private.owner.name} places the Hochberg Mining and Lumber Company token in #{hex.name}"
        end

        def remove_hochberg_token!
          hex = hochberg_token_hex
          return unless hex

          tile = hex.tile
          @hochberg_token_hex = nil
          hex.remove_assignment!(self.class::HOCHBERG_TOKEN)
          restore_printed_revenue!(tile)
          if @hochberg_replacement_tile == tile && @hochberg_original_tile
            original = @hochberg_original_tile
            update_tile_lists(original, tile)
            hex.lay(original)
          elsif @hochberg_added_town && tile.towns.include?(@hochberg_added_town)
            tile.towns.delete(@hochberg_added_town)
            tile.city_towns.delete(@hochberg_added_town)
          end
          @hochberg_original_tile = nil
          @hochberg_replacement_tile = nil
          @hochberg_added_town = nil
          clear_graph
          @log << "The #{hochberg_private.name} token in #{hex.name} is removed from the game"
        end

        def restore_printed_revenue!(tile)
          printed = @hochberg_printed_revenue.delete(tile.id)
          tile.towns.first.revenue = tile.towns.first.parse_revenue(printed) if printed && tile.towns.first
        end

        def update_tile_lists(tile, old_tile)
          super
          if old_tile.hex&.assigned?(self.class::BRANDT_TOKEN)
            copy_brandt_terrain!(old_tile, tile)
            old_tile.upgrades = []
          end
          return if !hochberg_token_hex || old_tile.hex != hochberg_token_hex

          printed = @hochberg_printed_revenue.delete(old_tile.id)
          old_tile.towns.first.revenue = old_tile.towns.first.parse_revenue(printed) if printed
          zero_hochberg_town!(tile)
        end

        def minor_d_token_hex
          hexes.find { |hex| hex.assigned?(@minor_d_token) }
        end

        def minor_d_token_name
          "+#{format_currency(self.class::MINOR_D_BONUS[@minor_d_token])}"
        end

        def place_minor_d_token!(hex)
          hex.assign!(@minor_d_token)
          @minor_d_ability.use!
          @log << "#{minor_d_private.owner.name} places Minor D's #{minor_d_token_name} token in #{hex.name}"
        end

        def minor_d_bonus(route)
          return 0 if minor_d_private&.owner != route.train.owner
          return 0 unless route.visited_stops.any? { |stop| stop.hex.assigned?(@minor_d_token) }

          self.class::MINOR_D_BONUS[@minor_d_token] * (route.train.multiplier || 1)
        end

        def hochberg_town_tile(tile)
          exits = tile.exits.sort
          @tiles.each do |candidate|
            next if candidate.color != tile.color || !candidate.towns.one? || !candidate.cities.empty?
            next if !candidate.double_towns.empty? || !candidate.offboards.empty?

            edges = candidate.edges.map(&:num)
            turn = (0..5).find { |t| edges.map { |e| (e + t) % 6 }.uniq.sort == exits }
            return [candidate, turn] if turn
          end
          nil
        end

        def zero_hochberg_town!(tile)
          town = tile.towns.first
          return unless town

          printed = town.revenue_to_render
          @hochberg_printed_revenue[tile.id] =
            printed.is_a?(Hash) ? printed.map { |phase, value| "#{phase}_#{value}" }.join('|') : printed.to_s
          town.revenue = town.parse_revenue('0')
        end

        def add_minor_d_ability!
          @minor_d_ability = Engine::Ability::AssignHexes.new(type: 'assign_hexes', hexes: [], count: 1, when: 'track',
                                                              owner_type: 'corporation')
          minor_d_private.add_ability(@minor_d_ability)
        end

        def remove_minor_d_token!
          hex = minor_d_token_hex
          return unless hex

          hex.remove_assignment!(@minor_d_token)
          @log << "Minor D's #{minor_d_token_name} token is removed from #{hex.name}"
        end

        def event_minor_d_token!
          return if !minor_d_private || minor_d_private.closed?

          remove_minor_d_token!
          minor_d_private.remove_ability(@minor_d_ability)
          @minor_d_token = self.class::MINOR_D_40_TOKEN
          add_minor_d_ability!
        end

        def return_minor_d_token!(minor)
          return if minor_d_private&.owner != minor || !minor_d_token_hex

          remove_minor_d_token!
          add_minor_d_ability!
        end

        def compute_stops(route, train = nil)
          train ||= route.train
          previous = @one_plus_one_city_limit
          marked = add_on_train?(:one_plus_one_marker, train) && (train.multiplier || 1) > 1
          @one_plus_one_city_limit = marked ? one_plus_one_city_limit(route, train) : nil
          super
        ensure
          @one_plus_one_city_limit = previous
        end

        def one_plus_one_marker?(corporation)
          !@minor_l_ability.nil? && corporation.abilities.include?(@minor_l_ability)
        end

        def train_add_ons(entity)
          add_ons = []
          add_ons << :pullman if pullman(entity)
          add_ons << :one_plus_one_marker if one_plus_one_marker?(entity)
          add_ons
        end

        def train_add_on_name(type)
          self.class::TRAIN_ADD_ONS[type]
        end

        def add_on_train(type)
          @round.add_on_trains[type] if @round.respond_to?(:add_on_trains)
        end

        def add_on_train?(type, train)
          !train.nil? && add_on_train(type) == train
        end

        def max_route_stops(train)
          distance = train.distance
          return { city: nil, town: nil } if distance.is_a?(Numeric)

          city_limit = distance.sum do |row|
            row['nodes'].include?('city') || row['nodes'].include?('offboard') ? row['pay'] : 0
          end
          { city: city_limit, town: nil }
        end

        def one_plus_one_marker_undoubled_revenue(route, stops)
          train = route.train
          multiplier = train.multiplier || 1
          return 0 if multiplier <= 1 || !add_on_train?(:one_plus_one_marker, train)

          towns, cities = stops.partition(&:town?)
          limit = @one_plus_one_city_limit || one_plus_one_city_limit(route, train)
          single = towns.map { |stop| stop.route_base_revenue(route.phase, train) }
          single << cities.map { |stop| stop.route_base_revenue(route.phase, train) }.min if !cities.empty? && cities.size > limit
          (multiplier - 1) * single.sum
        end

        def one_plus_one_city_limit(route, train)
          city_row = route_train_distance(route, train).find { |row| row['nodes'].include?('city') }
          city_row['pay'] - 1
        end

        def pullman_bonus(route)
          return 0 unless add_on_train?(:pullman, route.train)

          route.train.level * pullman_bonus_per_level
        end

        def revenue_str(route)
          str = super
          orient_express_bonus_route?(route) ? "#{str} + Orient Express" : str
        end

        def check_connected(route, corporation)
          route.connection_data.each_cons(2) do |a, b|
            next if !a[:chain][:paths].empty? && !b[:chain][:paths].empty?

            raise GameError, 'Route is not connected' if a[:right].blocks?(corporation)
          end

          connected = land_stretches(route.connection_data).all? do |paths|
            paths.each_cons(2).all? do |a, b|
              wcf_pass?(a, b) ? can_use_lille_ferry?(corporation) : a.connects_to?(b, corporation)
            end
          end
          raise GameError, 'Route is not connected' unless connected
        end

        def wcf_pass?(entering, leaving)
          [entering, leaving].all? { |path| path.nodes.include?(lille_city) } &&
            [entering, leaving].any? { |path| wcf_path?(path) }
        end

        def lille_city
          hex_by_id('N31')&.tile&.cities&.first
        end

        def wcf_path?(path)
          path.exits.include?(ports['N31'].keys.first)
        end

        def wcf_reserved?
          !wcf_placeholder.nil?
        end

        def can_use_lille_ferry?(corporation)
          wcf_reserved? || lille_city.tokened_by?(corporation)
        end

        def can_pass_through_lille_by_land?(corporation)
          !lille_city.blocks?(corporation)
        end

        def can_continue_through_lille?(entering, leaving, corporation)
          return can_use_lille_ferry?(corporation) if wcf_path?(entering) != wcf_path?(leaving)

          can_pass_through_lille_by_land?(corporation)
        end

        def remove_wcf_placeholder!
          @wcf_placeholder&.remove!
          @wcf_placeholder = nil
          resolve_private_state!(white_cliffs_ferry_private)
        end

        def sea_zone(hex_id)
          @sea_zone_by_hex ||= self.class::SEA_ZONES.each_with_object({}) do |(zone, data), by_hex|
            data[:hexes].each { |id| by_hex[id] = zone }
          end
          @sea_zone_by_hex[hex_id]
        end

        def sea(zone)
          self.class::SEA_ZONES[zone][:sea]
        end

        def port_sea_zone(hex_id, exit)
          return sea_zone(ports[hex_id][:offshore][:hex]) if exit == :offshore

          neighbor = hex_by_id(hex_id).all_neighbors[exit]
          neighbor && sea_zone(neighbor.id)
        end

        def sea_zone_neighbors
          @sea_zone_neighbors ||= begin
            neighbors = self.class::SEA_ZONES.keys.to_h { |zone| [zone, []] }
            self.class::SEA_ZONES.each do |zone, data|
              data[:hexes].each do |id|
                next unless (hex = hex_by_id(id))

                hex.all_neighbors.each_value do |neighbor|
                  other = sea_zone(neighbor.id)
                  neighbors[zone] << other if other && other != zone
                end
              end
            end
            self.class::CHANNEL_PASSAGES.each do |a, b|
              neighbors[a] << b
              neighbors[b] << a
            end
            neighbors.transform_values(&:uniq)
          end
        end

        def sea_zone_distance(from_zone, to_zone)
          @sea_zone_distances ||= {}
          @sea_zone_distances[from_zone] ||= begin
            distance = { from_zone => 1 }
            queue = [from_zone]
            until queue.empty?
              zone = queue.shift
              sea_zone_neighbors[zone].each do |other|
                next if distance.key?(other)

                distance[other] = distance[zone] + 1
                queue << other
              end
            end
            distance
          end
          @sea_zone_distances[from_zone][to_zone]
        end

        def ports
          self.class::PORTS
        end

        def port_sea_zones(port)
          ports.dig(*port)&.dig(:sea_zones) || 1
        end

        def port_distance(from_port, to_port)
          distance = sea_zone_distance(port_sea_zone(*from_port), port_sea_zone(*to_port))
          distance && (distance + port_sea_zones(from_port) + port_sea_zones(to_port) - 2)
        end

        def token_string(corporation)
          "#{count_available_tokens(corporation)}/#{corporation.tokens.count { |token| token.type != :pass_through }}"
        end

        private

        def affordable_yellow_lay_exits(entity, hex, tile, points_spent, points, tile_lay_cost)
          return [] if tile.color != :white || !hex_within_national_region?(entity, hex)

          points_spent += tile_point_cost(entity, old_tile: tile)
          return [] if points_spent > points

          tile_lay_cost += upgrade_cost(tile, hex, entity, entity, log: false)
          return [] unless can_spend_without_first_round_insolvency?(entity, tile_lay_cost)
          return [] unless tiles.any? { |yellow| yellow.color == :yellow && upgrades_to?(tile, yellow) }

          (0..5).map { |exit| [hex, exit, points_spent, tile_lay_cost] }
        end

        def location_hexes(names)
          hexes.select { |hex| names.include?(location_name(hex.id)) }
        end

        def orient_express_bonus_route?(route)
          orient_express_run?(route) && route.equal?(orient_express_route(route.routes.empty? ? [route] : route.routes))
        end

        def terrain_discount_minor(entity, tile)
          corp = owning_corporation(entity)
          return unless corp

          return corporation_by_id('E') if corp.abilities.include?(@minor_e_ability) &&
                                          tile.terrain.intersect?(self.class::BLUE_TERRAIN)

          return unless corp.abilities.include?(@minor_f_ability)
          return unless tile.terrain.intersect?(self.class::GREEN_TERRAIN)

          corporation_by_id('F')
        end

        def owning_corporation(entity)
          resolved = entity.corporation? ? entity : entity.owner
          resolved&.corporation? ? resolved : nil
        end
      end
    end
  end
end
