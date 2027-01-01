# frozen_string_literal: true

require_relative '../g_1846/game'
require_relative 'entities'
require_relative 'map'
require_relative 'meta'
require_relative 'graph'
require_relative '../company_price_up_to_face'
require_relative '../base'
require_relative '../stubs_are_restricted'

module Engine
  module Game
    module G1833NE
      class Game < Game::Base
        include_meta(G1833NE::Meta)
        include Entities
        include Map
        include CompanyPriceUpToFace
        include StubsAreRestricted

        attr_accessor :last_action, :lowell_merchants_company_activated

        BANK_CASH = 10_000
        STARTING_CASH = { 3 => 600, 4 => 450, 5 => 400 }.freeze

        CAPITALIZATION = :incremental
        HOME_TOKEN_TIMING = :float
        MUST_SELL_IN_BLOCKS = true
        POOL_SHARE_DROP = :left_block
        SELL_AFTER = :p_any_operate
        SELL_BUY_ORDER = :sell_buy
        SELL_MOVEMENT = :left_block_pres

        EBUY_FROM_OTHERS = :never
        EBUY_DEPOT_TRAIN_MUST_BE_CHEAPEST = false
        MUST_EMERGENCY_ISSUE_BEFORE_EBUY = true
        MUST_BUY_TRAIN = :always
        TILE_COST = 20

        SHERBROOKE_HEX = 'F5'
        BOSTON_HEX = 'G22'
        SPIKE_HEXES = %w[G22 I14].freeze
        RESTRICTED_BROWN_TILES = %w[N51 N52 N53].freeze
        FULL_BROWN_TILES = %w[N50 N54].freeze
        MONTREAL_HEX = 'B3'
        DH_COMPANY = 'P6'
        DH_HEX = 'A12'
        DH_PURCHASE_FEE = 40
        OGDENSBURG_COMPANY = 'P4'
        OGDENSBURG_HEX = 'A6'
        OFFBOARD_TOKEN_COMPANIES = { OGDENSBURG_COMPANY => OGDENSBURG_HEX, DH_COMPANY => DH_HEX }.freeze
        OGDENSBURG_DOUBLING_PHASES = %w[I II III].freeze
        CONNECTION_BONUS_TIERS = { 'I' => :i_ii, 'II' => :i_ii, 'III' => :iii_iv, 'IV' => :iii_iv, 'V' => :v }.freeze

        DIRECT_CONNECTION_BONUSES = [
          {
            label: 'Albany/Troy and Boston direct bonus',
            pair: %w[Albany Boston],
            values: { i_ii: 100, iii_iv: 0, v: 0 },
          },
          {
            label: 'Albany/Troy and Boston direct bonus',
            pair: %w[Troy Boston],
            values: { i_ii: 100, iii_iv: 0, v: 0 },
          },
          {
            label: 'NYC and Boston direct bonus',
            pair: ['New York', 'Boston'],
            values: { i_ii: 0, iii_iv: 60, v: 80 },
          },
          {
            label: 'Montreal and Boston direct bonus',
            pair: %w[Montreal Boston],
            values: { i_ii: 150, iii_iv: 200, v: 0 },
          },
          {
            label: 'Ogdensburg and Boston direct bonus',
            pair: ['Ogdensburg RR', 'Boston'],
            values: { i_ii: 120, iii_iv: 180, v: 0 },
          },
          {
            label: 'Montreal and Portland direct bonus',
            pair: %w[Montreal Portland],
            values: { i_ii: 60, iii_iv: 120, v: 80 },
          },
          {
            label: 'Montreal and New Haven/Norwich direct bonus',
            pair: ['Montreal', 'New Haven'],
            values: { i_ii: 0, iii_iv: 50, v: 80 },
          },
          {
            label: 'Montreal and New Haven/Norwich direct bonus',
            pair: %w[Montreal Norwich],
            values: { i_ii: 0, iii_iv: 50, v: 80 },
          },
        ].map(&:freeze).freeze

        PORT_CITIES = ['New Haven', 'Norwich'].freeze

        INTERCONNECTION_BONUSES = [
          {
            label: 'Albany/Troy to Boston interconnection bonus',
            pair: %w[Albany Boston],
            values: { i_ii: 50, iii_iv: 0, v: 0 },
          },
          {
            label: 'Albany/Troy to Boston interconnection bonus',
            pair: %w[Troy Boston],
            values: { i_ii: 50, iii_iv: 0, v: 0 },
          },
          {
            label: 'Boston to Montreal interconnection bonus',
            pair: %w[Boston Montreal],
            values: { i_ii: 30, iii_iv: 50, v: 0 },
          },
          {
            label: 'Montreal to Boston interconnection bonus',
            pair: %w[Montreal Boston],
            values: { i_ii: 70, iii_iv: 90, v: 0 },
          },
          {
            label: 'Boston to Ogdensburg interconnection bonus',
            pair: ['Boston', 'Ogdensburg RR'],
            values: { i_ii: 30, iii_iv: 50, v: 0 },
          },
          {
            label: 'Ogdensburg to Boston interconnection bonus',
            pair: ['Ogdensburg RR', 'Boston'],
            values: { i_ii: 40, iii_iv: 70, v: 0 },
          },
          {
            label: 'Montreal to Portland interconnection bonus',
            pair: %w[Montreal Portland],
            values: { i_ii: 30, iii_iv: 60, v: 40 },
          },
          {
            label: 'Portland to Montreal interconnection bonus',
            pair: %w[Portland Montreal],
            values: { i_ii: 30, iii_iv: 60, v: 40 },
          },
        ].map(&:freeze).freeze

        EARLY_CLOSING_COMPANIES = %w[P1 P2].freeze

        EVENTS_TEXT = Base::EVENTS_TEXT.merge(
          'close_player_companies' => [
            'Player Companies Close',
            'Companies owned by players close, as do P1 and P2. Companies owned by corporations stop paying revenue',
          ],
          'close_companies' => ['Companies Close', 'All companies except P6 close'],
        ).freeze

        BANKRUPTCY_ENDS_GAME_AFTER = :all_but_one
        GAME_END_CHECK = {
          bankrupt: :immediate,
          bank: :full_or,
          all_closed: :immediate,
          final_train: :one_more_full_or_set,
        }.freeze

        CERT_LIMIT = {
          3 => { 14 => 35, 13 => 33, 12 => 30, 11 => 28, 10 => 26, 9 => 24, 8 => 22, 7 => 19, 6 => 16, 5 => 14 },
          4 => { 14 => 26, 13 => 25, 12 => 23, 11 => 21, 10 => 20, 9 => 18, 8 => 16, 7 => 14, 6 => 12, 5 => 10 },
          5 => { 14 => 21, 13 => 20, 12 => 18, 11 => 17, 10 => 16, 9 => 14, 8 => 13, 7 => 11, 6 => 10, 5 => 8 },
        }.freeze

        TILE_LAYS = [{ lay: true, upgrade: true }, { lay: true, upgrade: :not_if_upgraded }].freeze

        MARKET = [
          %w[0c 10 20 30 40p 50p 60p 70p 80p 90p 100p 112p 124p 137p 150p
             165 180 195 212 230 250 270 295 320 345 375 405 440 475 510 550 590 630 680 730],
           ].freeze

        PHASES = [
          {
            name: 'I',
            train_limit: 3,
            tiles: [:yellow],
            operating_rounds: 2,
            status: ['can_buy_companies'],
          },
          {
            name: 'II',
            train_limit: 3,
            on: '3/5',
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: ['can_buy_companies'],
          },
          {
            name: 'III',
            on: '4/7',
            train_limit: 3,
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: 'IV',
            on: '6/9',
            train_limit: 2,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
          },
          {
            name: 'V',
            on: '7+3',
            train_limit: 2,
            tiles: %i[yellow green brown gray],
            operating_rounds: 2,
          },
        ].freeze

        TRAINS = [
          {
            name: '2',
            distance: 2,
            price: 75,
            num: 8,
            obsolete_on: '3+3',
            rusts_on: '5+3',
            variants: [
              {
                name: '2+1',
                distance: [{ 'nodes' => ['town'], 'pay' => 1, 'visit' => 1 },
                           { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
                price: 100,
              },
            ],
          },
          {
            name: '3/5',
            distance: [{ 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 5 }],
            price: 180,
            num: 5,
            obsolete_on: '6/9',
            rusts_on: '7+3',
            variants: [
              {
                name: '2+2',
                distance: [{ 'nodes' => ['town'], 'pay' => 2, 'visit' => 2 },
                           { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
                price: 140,
              },
            ],
          },
          {
            name: '4/7',
            distance: [{ 'nodes' => %w[city offboard town], 'pay' => 4, 'visit' => 7 }],
            price: 320,
            num: 6,
            obsolete_on: '7+3',
            variants: [
              {
                name: '3+3',
                distance: [{ 'nodes' => ['town'], 'pay' => 3, 'visit' => 3 },
                           { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 }],
                price: 230,
              },
            ],
            events: [{ 'type' => 'close_player_companies' }],
          },
          {
            name: '6/9',
            distance: [{ 'nodes' => %w[city offboard town], 'pay' => 6, 'visit' => 9 }],
            price: 750,
            num: 3,
            variants: [
              {
                name: '5+3',
                distance: [{ 'nodes' => ['town'], 'pay' => 3, 'visit' => 3 },
                           { 'nodes' => %w[city offboard town], 'pay' => 5, 'visit' => 5 }],
                price: 640,
              },
            ],
            events: [
              { 'type' => 'close_companies' },
              { 'type' => 'remove_bonuses' },
              { 'type' => 'remove_reservations' },
            ],
          },
          {
            name: '7+3',
            distance: [{ 'nodes' => ['town'], 'pay' => 3, 'visit' => 3 },
                       { 'nodes' => %w[city offboard town], 'pay' => 7, 'visit' => 7 }],
            price: 950,
            num: 15,
          },
        ].freeze

        def num_trains(train)
          return takeover_game? ? 5 : 3 if train[:name] == '6/9'

          train[:num]
        end

        def setup
          setup_company_price_up_to_face

          @last_action = nil
          @lowell_merchants_company_activated = false
        end

        def ipo_name(_entity = nil)
          'Treasury'
        end

        def new_auction_round
          Engine::Round::Auction.new(self, [
            G1833NE::Step::WaterfallAuction,
          ])
        end

        def stock_round
          Engine::Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            Engine::Step::Assign,
            G1846::Step::BuySellParShares,
          ])
        end

        def operating_round(round_num)
          @round_num = round_num
          G1833NE::Round::Operating.new(self, [
            G1846::Step::Bankrupt,
            Engine::Step::Assign,
            Engine::Step::SpecialToken,
            G1833NE::Step::SpecialTrack,
            G1833NE::Step::BuyCompany,
            G1846::Step::IssueShares,
            G1833NE::Step::TrackAndToken,
            G1833NE::Step::Route,
            G1846::Step::Dividend,
            Engine::Step::DiscardTrain,
            G1833NE::Step::BuyTrain,
            [G1833NE::Step::BuyCompany, { blocks: true }],
          ], round_num: round_num)
        end

        def takeover_round
          G1833NE::Round::Takeover.new(self, [
            G1833NE::Step::ViewAcquirable,
            G1833NE::Step::TakeoverCorporation,
          ])
        end

        def next_round!
          @round =
            case @round
            when Engine::Round::Stock
              @operating_rounds = @phase.operating_rounds
              reorder_players
              new_operating_round
            when Engine::Round::Operating
              remove_lowell_merchants_ability! if @lowell_merchants_company_activated
              if @round.round_num < @operating_rounds
                or_round_finished
                new_operating_round(@round.round_num + 1)
              elsif takeover_game? && @phase.name != 'I'
                or_round_finished
                or_set_finished
                new_takeover_round
              else
                @turn += 1
                or_round_finished
                new_stock_round
              end
            when G1833NE::Round::Takeover
              new_stock_round
            when init_round.class
              init_round_finished
              reorder_players
              new_stock_round
            end
        end

        def new_takeover_round
          @log << '-- Takeover Round -- '
          takeover_round
        end

        def operating_order
          corporations = @corporations.select(&:floated?)
          if @turn == 1 && (@round_num || 1) == 1
            corporations.sort_by! do |c|
              sp = c.share_price
              [sp.price, sp.corporations.find_index(c)]
            end
          else
            corporations.sort!
          end
        end

        def upgrade_cost(tile, hex, entity, spender)
          [self.class::TILE_COST, super].max
        end

        def spike_tile?(tile)
          self.class::SPIKE_HEXES.include?(tile.hex&.id)
        end

        def upgrades_to?(from, to, special = false, selected_company: nil)
          return false if self.class::RESTRICTED_BROWN_TILES.include?(to.name) && full_brown_tile_fits?(from.hex)
          return super unless spike_tile?(from)

          upgrades_to_correct_color?(from, to) && upgrades_to_correct_label?(from, to)
        end

        # N50/N54 have all six exits: they fit unless an edge is blocked
        def full_brown_tile_fits?(hex)
          return false unless hex

          hex.neighbors.size == 6 && @tiles.any? { |t| self.class::FULL_BROWN_TILES.include?(t.name) }
        end

        def legal_tile_rotation?(entity, hex, tile)
          return tile.rotation.zero? if hex.id == self.class::BOSTON_HEX

          super
        end

        def show_map_legend?
          true
        end

        def map_legend(font_color, yellow, green, brown, _gray, *_extra_colors)
          [
            # table-wide props
            {
              style: {
                margin: '0.5rem 0 0.5rem 0',
                border: '1px solid',
                borderCollapse: 'collapse',
              },
            },
            # header
            [
              { text: 'Interconnection bonuses', props: { style: { border: '1px solid', textAlign: 'center' } } },
              {
                text: 'I',
                props: {
                  style: {
                    border: '1px solid',
                    color: 'black',
                    background: "linear-gradient(135deg, #{yellow} 50%, #{green} 50%)",
                  },
                },
              },
              {
                text: 'III',
                props: {
                  style: {
                    border: '1px solid',
                    color: 'black',
                    background: "linear-gradient(135deg, #98ff98 50%, #{brown} 50%)",
                  },
                },
              },
              {
                text: 'V',
                props: {
                  style: {
                    border: '1px solid',
                    color: 'black',
                    backgroundColor: 'gray',
                  },
                },
              },
              { text: 'Direct bonuses', props: { style: { border: '1px solid', textAlign: 'center' } } },
              {
                text: 'I',
                props: {
                  style: {
                    border: '1px solid',
                    color: 'black',
                    background: "linear-gradient(135deg, #{yellow} 50%, #{green} 50%)",
                  },
                },
              },
              {
                text: 'III',
                props: {
                  style: {
                    border: '1px solid',
                    color: 'black',
                    background: "linear-gradient(135deg, #98ff98 50%, #{brown} 50%)",
                  },
                },
              },
              {
                text: 'V',
                props: {
                  style: {
                    border: '1px solid',
                    color: 'black',
                    backgroundColor: 'gray',
                  },
                },
              },
            ],
            # body
            [
              {
                text: 'Montreal to Portland',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '30', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '60', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '40', props: { style: { border: '1px solid', textAlign: 'center' } } },
              {
                text: 'Montreal ending at New Haven or Norwich',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '-', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '50', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '80', props: { style: { border: '1px solid', textAlign: 'center' } } },
            ],
            [
              {
                text: 'Montreal to Boston',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '70', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '90', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid', textAlign: 'center' } } },
              {
                text: 'Montreal/Ogdensburg and Boston',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '50', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '60', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid', textAlign: 'center' } } },
            ],
            [
              {
                text: 'Ogdensburg to Boston',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '40', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '70', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid', textAlign: 'center' } } },
              {
                text: 'New York and Boston',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '- ', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '60', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '80', props: { style: { border: '1px solid', textAlign: 'center' } } },
            ],
            [
              {
                text: 'Albany/Troy to Boston',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '50', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid',  textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid',  textAlign: 'center' } } },
              {
                text: 'Albany/Troy and Boston',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '50', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid',  textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid',  textAlign: 'center' } } },
            ],
            [
              {
                text: 'Portland to Montreal',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '30', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '60', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '40', props: { style: { border: '1px solid', textAlign: 'center' } } },
            ],
            [
              {
                text: 'Boston to Montreal',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '30', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '50', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid', textAlign: 'center' } } },
            ],
            [
              {
                text: 'Boston to Ogdensburg',
                props: { style: { border: "1px solid #{font_color}" } },
              },
              { text: '30', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '50', props: { style: { border: '1px solid', textAlign: 'center' } } },
              { text: '-', props: { style: { border: '1px solid', textAlign: 'center' } } },
            ],
          ]
        end

        def sellable_bundles(player, corporation)
          return [] if corporation.receivership?

          super
        end

        def buying_power(entity, **)
          entity.cash + (issuable_shares(entity).map(&:price).max || 0)
        end

        def total_emr_buying_power(player, corporation)
          emergency = (issuable = emergency_issuable_cash(corporation)).zero?
          corporation.cash + issuable + liquidity(player, emergency: emergency)
        end

        def issuable_shares(entity)
          return [] unless entity.corporation?
          return [] unless round.steps.find { |step| step.instance_of?(G1846::Step::IssueShares) }.active?

          num_shares = entity.num_player_shares - entity.num_market_shares
          bundles = bundles_for_corporation(entity, entity)
          share_price = stock_market.find_share_price(entity, :left).price

          bundles
            .each { |bundle| bundle.share_price = share_price }
            .reject { |bundle| bundle.num_shares > num_shares }
        end

        def redeemable_shares(entity)
          return [] unless entity.corporation?
          return [] unless round.steps.find { |step| step.instance_of?(G1846::Step::IssueShares) }.active?

          share_price = stock_market.find_share_price(entity, :right).price

          bundles_for_corporation(share_pool, entity)
            .each { |bundle| bundle.share_price = share_price }
            .reject { |bundle| entity.cash < bundle.price }
        end

        def emergency_issuable_bundles(corp)
          return [] if corp.trains.any?
          return [] if @round.emergency_issued
          return [] unless (train = @depot.min_depot_train)

          min_train_price, max_train_price = train.variants.map { |_, v| v[:price] }.minmax
          return [] if corp.cash >= max_train_price

          bundles = bundles_for_corporation(corp, corp)

          num_issuable_shares = corp.num_player_shares - corp.num_market_shares
          bundles.reject! { |bundle| bundle.num_shares > num_issuable_shares }

          bundles.each do |bundle|
            directions = [:left] * (1 + bundle.num_shares)
            bundle.share_price = stock_market.find_share_price(corp, directions).price
          end

          # cannot issue shares that generate no money
          bundles.reject! { |b| b.price.zero? }

          bundles.sort_by!(&:price)

          # Cannot issue more shares than needed to buy the train from the bank
          # (but may buy either variant)
          train_buying_bundles = bundles.select { |b| (corp.cash + b.price) >= min_train_price }
          if train_buying_bundles.any?
            bundles = train_buying_bundles

            index = bundles.find_index { |b| (corp.cash + b.price) >= max_train_price }
            return bundles.take(index + 1) if index

            return bundles
          end

          # if a train cannot be afforded, issue all possible shares
          biggest_bundle = bundles.max_by(&:num_shares)
          return [biggest_bundle] if biggest_bundle

          []
        end

        def takeover_game?
          @takeover_game ||= @optional_rules&.include?(:takeover_game)
        end

        def init_graph
          G1833NE::Graph.new(self)
        end

        def token_graph_for_entity(_entity)
          @token_graph ||= Engine::Graph.new(self)
        end

        def extension_graph
          @extension_graph ||= G1833NE::Graph.new(self, no_blocking: true)
        end

        def clear_graph
          super
          @token_graph&.clear
          @extension_graph&.clear
        end

        def clear_graph_for_entity(entity)
          super
          @extension_graph&.clear
        end

        def clear_route_graphs_for(corporation)
          @graph.clear_graph_for(corporation)
          extension_graph.clear_graph_for(corporation)
        end

        def offboard_token_nodes(corporation)
          return [] unless corporation

          OFFBOARD_TOKEN_COMPANIES.flat_map do |company_id, hex_id|
            company_by_id(company_id).owner == corporation ? hex_by_id(hex_id).tile.offboards : []
          end
        end

        # Lets a route count the P4/P6 off-boards as tokens.
        def city_tokened_by?(city, entity)
          super || offboard_token_nodes(entity).include?(city)
        end

        # P4/P6 change which off-boards act as tokens for the buyer
        def company_bought(company, buyer)
          clear_route_graphs_for(buyer) if OFFBOARD_TOKEN_COMPANIES.key?(company.id)
        end

        def event_close_player_companies!
          @log << '-- Event: Player-owned companies close; corporation-owned companies stop paying revenue --'
          @companies.each do |company|
            if company.owned_by_corporation? && !early_closing_company?(company)
              company.revenue = 0
            else
              company.close!
            end
          end
        end

        def early_closing_company?(company)
          self.class::EARLY_CLOSING_COMPANIES.include?(company.id)
        end

        # P4 closing removes A6 as a token for its owner
        def event_close_companies!
          owner = ogdensburg_company.owner
          super
          clear_route_graphs_for(owner) if owner&.corporation?
        end

        def check_other(route)
          super
          return if route.visited_stops.none? { |stop| stop.hex.id == DH_HEX }
          return if company_by_id(DH_COMPANY).owner == route.corporation

          raise GameError, "Only the owner of the D&H RR may run to #{DH_HEX}"
        end

        def check_connected(route, corporation)
          return super if extension(route).empty?

          super(route, nil)
          return unless interconnection_bonuses(route, route.visited_stops, extension(route)).empty?

          raise GameError, 'An interconnection extension must end at a location that earns an interconnection bonus'
        end

        def visited_stops(route)
          route.shared_cache[:trial_main_run] || find_main_run(route)
        end

        def revenue_stops(route)
          route.visited_stops
        end

        def extension(route)
          main_run = route.visited_stops
          stops = all_stops(route)
          stops = stops.reverse unless stops.first == main_run.first
          stops.drop(main_run.size)
        end

        def find_main_run(route)
          stops = all_stops(route)
          return stops if !includes_token?(route, stops) || train_can_run?(route, stops)

          main_runs = [stops, stops.reverse].flat_map { |ordered_stops| possible_main_runs(route, ordered_stops) }
          main_runs.max_by { |main_run| revenue_with_main_run(route, main_run) } || stops
        end

        def all_stops(route)
          route.connection_data.flat_map { |connection| [connection[:left], connection[:right]] }.compact.uniq
        end

        def possible_main_runs(route, ordered_stops)
          main_runs = (2...ordered_stops.size).map { |size| ordered_stops.first(size) }
          runnable = main_runs.take_while { |main_run| train_can_run?(route, main_run) }
          runnable.reverse.select do |main_run|
            includes_token?(route, main_run) && can_earn_interconnection?(route, main_run, ordered_stops)
          end
        end

        def can_earn_interconnection?(route, main_run, ordered_stops)
          passed_locations = location_names(ordered_stops[main_run.size..-2])
          destinations = interconnections_from(route, main_run).map { |connection| connection[:pair].last }
          unused_stops = extension_graph.connected_nodes(route.corporation).keys - ordered_stops[0..-2]
          (destinations - passed_locations).intersect?(location_names(unused_stops))
        end

        def includes_token?(route, stops)
          stops.any? { |stop| city_tokened_by?(stop, route.corporation) }
        end

        def train_can_run?(route, stops)
          stops[1..-2].none? { |stop| stop.blocks?(route.corporation) } &&
            stops.uniq(&:hex).size == stops.size &&
            fits_train?(route, stops)
        end

        def fits_train?(route, stops)
          check_distance(route, stops)
          true
        rescue RouteTooLong
          false
        end

        def revenue_with_main_run(route, main_run)
          trial = Engine::Route.new(self, route.phase, route.train, connection_data: route.connection_data)
          trial.shared_cache[:trial_main_run] = main_run
          return 0 if interconnection_bonuses(trial, main_run, extension(trial)).empty?

          trial.revenue
        rescue GameError
          0
        end

        # A12 is worth $0 unless the route goes to or through Montreal
        def revenue_for(route, stops)
          run = counted_run(route, stops)
          revenue = super + route_bonuses(route, run).sum(&:last)
          return revenue if run.any? { |stop| stop.hex.id == MONTREAL_HEX }

          revenue - stops.sum { |stop| stop.hex.id == DH_HEX ? stop.route_revenue(route.phase, route.train) : 0 }
        end

        def counted_run(route, stops)
          return [] if stops.empty?

          visited = route.visited_stops
          visited[visited.index(stops.first)..visited.index(stops.last)]
        end

        def revenue_str(route)
          run = counted_run(route, route.stops)
          bonuses = route_bonuses(route, run).map { |label, value| "#{label} #{format_currency(value)}" }
          bonuses.empty? ? stop_names(route) : "#{stop_names(route)} (#{bonuses.join(', ')})"
        end

        def stop_names(route)
          names = route.visited_stops.map { |stop| stop.hex.name } + extension(route).map { |stop| "(#{stop.hex.name})" }
          names.join('-')
        end

        def route_bonuses(route, run)
          direct_connection_bonuses(route, run) + interconnection_bonuses(route, run, extension(route))
        end

        def direct_connection_bonuses(route, run)
          locations = location_names(run)
          ports_passed_through = self.class::PORT_CITIES - [locations.first, locations.last]
          locations -= ports_passed_through

          connections = self.class::DIRECT_CONNECTION_BONUSES.select do |connection|
            (connection[:pair] & locations) == connection[:pair]
          end
          earned_bonuses(connections, route)
        end

        def interconnection_bonuses(route, run, extension)
          return [] if extension.empty?

          destination = extension.last.tile.location_name
          connections = interconnections_from(route, run).select { |connection| connection[:pair].last == destination }
          [earned_bonuses(connections, route).max_by(&:last)].compact
        end

        def interconnections_from(route, run)
          origins = location_names(run[0..-2])
          self.class::INTERCONNECTION_BONUSES.select do |connection|
            origins.include?(connection[:pair].first) && bonus_value(connection, route).positive?
          end
        end

        def earned_bonuses(connections, route)
          connections.uniq { |connection| connection[:label] }.filter_map do |connection|
            value = bonus_value(connection, route)
            [connection[:label], value] if value.positive?
          end
        end

        def location_names(stops)
          stops.map { |stop| stop.tile.location_name }
        end

        def bonus_value(connection, route)
          value = connection[:values][self.class::CONNECTION_BONUS_TIERS[route.phase.name]]
          value *= 2 if starts_at_ogdensburg?(connection) && ogdensburg_doubling?(route)
          value
        end

        def starts_at_ogdensburg?(connection)
          connection[:pair].first == ogdensburg_hex.location_name
        end

        def ogdensburg_hex
          @ogdensburg_hex ||= hex_by_id(self.class::OGDENSBURG_HEX)
        end

        def ogdensburg_doubling?(route)
          self.class::OGDENSBURG_DOUBLING_PHASES.include?(route.phase.name) &&
            ogdensburg_company.owner == route.corporation
        end

        def ogdensburg_company
          @ogdensburg_company ||= company_by_id(self.class::OGDENSBURG_COMPANY)
        end

        def lowell_merchants_company
          @lowell_merchants_company ||= company_by_id('P2')
        end

        def activate_lowell_merchants_company!
          @lowell_merchants_company_activated = true
        end

        def remove_lowell_merchants_ability!
          @lowell_merchants_company_activated = false
          return if lowell_merchants_company.closed?

          corp = lowell_merchants_company.owner
          ability = corp.all_abilities.find { |a| a.type == :tile_discount }

          corp.remove_ability(ability)
          return unless hex_by_id('G20').tile.color == :white

          @log << "#{corp.name} forfeits #{lowell_merchants_company.name}'s ability to lay a tile in G20 for free."
        end
      end
    end
  end
end
