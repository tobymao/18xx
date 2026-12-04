# frozen_string_literal: true

require_relative '../g_1822/game'
require_relative 'entities'
require_relative 'map'
require_relative 'meta'
require_relative 'round/industry_auction'
require_relative 'step/buy_train'
require_relative 'step/first_turn_housekeeping'
require_relative 'step/industry_auction'
require_relative 'step/minor_acquisition'
require_relative 'step/track'

module Engine
  module Game
    module G1887
      class Game < G1822::Game
        include_meta(G1887::Meta)
        include G1887::Entities
        include G1887::Map

        CURRENCY_FORMAT_STR = '$%s'

        BANK_CASH = 99_999

        CERT_LIMIT = { 3 => 18, 4 => 14, 5 => 11, 6 => 10 }.freeze

        STARTING_CASH = { 3 => 700, 4 => 525, 5 => 420, 6 => 350 }.freeze

        # Unlimited bid cubes
        BIDDING_TOKENS = { '3': 99, '4': 99, '5': 99, '6': 99 }.freeze
        BIDDING_TOKENS_PER_ACTION = 1

        BIDDING_BOX_MINOR_COUNT = 3
        BIDDING_BOX_START_MINOR = nil

        STARTING_COMPANIES = [
          *PRIVATES.map(&:first),
          *RAILROAD_MINORS.map { |id, *| "M#{id}" },
          *INDUSTRIES.map { |id, *| "I#{id}" },
          *MAJORS.each_index.map { |i| "C#{i + 1}" },
        ].freeze

        STARTING_CORPORATIONS = [
          *RAILROAD_MINORS.map(&:first),
          *INDUSTRIES.map(&:first),
          *MAJORS.map(&:first),
        ].freeze

        COMPANY_INDUSTRY_PREFIX = 'I'
        INDUSTRY_IDS = INDUSTRIES.map(&:first).freeze
        INDUSTRIES_IN_AUCTION = 6
        INDUSTRY_BID_INCREMENT = 5
        INDUSTRY_PAR_PRICE = 30
        INDUSTRY_FLOAT_CASH = 60
        INDUSTRY_HOMES = INDUSTRIES.map(&:last).freeze
        INDUSTRY_UPGRADE_COST = { yellow: 50, green: 100, brown: 150 }.freeze
        INDUSTRY_TILE_COLORS = %i[white yellow green brown].freeze

        STOCKMARKET_COLORS = Base::STOCKMARKET_COLORS.merge(
          par_1: :blue,
          par: :yellow,
        ).freeze
        MARKET_TEXT = Base::MARKET_TEXT.merge(
          par_1: 'Par (majors, and minors from phase 3)',
          par: 'Par (minors)',
        )

        MARKET = [
          %w[30 35 40 45 50p 60x 70x 80x 90x 100x 115 130 150 175 200 230 260 300 350 400 450 500],
        ].freeze

        SELL_MOVEMENT = :left_per_10_if_pres_else_left_one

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
            on: '2D',
            train_limit: { minor: 2, major: 4 },
            tiles: [:yellow],
            status: %w[can_convert_concessions minor_float_phase2],
            operating_rounds: 2,
          },
          {
            name: '3',
            on: '3D',
            train_limit: { minor: 2, major: 4 },
            tiles: %i[yellow green],
            status: %w[can_buy_trains can_convert_concessions can_par minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '4',
            on: '4D+',
            train_limit: { minor: 1, major: 3 },
            tiles: %i[yellow green],
            status: %w[can_buy_trains can_convert_concessions can_par minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '5',
            on: '5',
            train_limit: { minor: 1, major: 3 },
            tiles: %i[yellow green brown],
            status: %w[can_buy_trains can_convert_concessions can_par minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '6',
            on: '6',
            train_limit: { minor: 1, major: 2 },
            tiles: %i[yellow green brown],
            status: %w[can_buy_trains can_convert_concessions can_par minor_float_phase3on],
            operating_rounds: 2,
          },
          {
            name: '7',
            on: '7',
            train_limit: { minor: 1, major: 2 },
            tiles: %i[yellow green brown gray],
            status: %w[can_buy_trains can_convert_concessions can_par minor_float_phase3on],
            operating_rounds: 2,
          },
        ].freeze

        L_DISTANCE = [
          { 'nodes' => ['city'], 'pay' => 1, 'visit' => 1 },
          { 'nodes' => ['town'], 'pay' => 1, 'visit' => 1 },
        ].freeze

        TRAINS = [
          {
            name: 'L',
            distance: L_DISTANCE,
            num: 19,
            price: 60,
            rusts_on: '3D',
            variants: [
              {
                name: '2D',
                distance: 2,
                price: 120,
                rusts_on: '4D+',
                available_on: '1',
              },
            ],
          },
          { name: '3D', distance: 3, num: 3, price: 160, rusts_on: '6' },
          { name: '3D+', distance: 3, num: 2, price: 160, rusts_on: '7' },
          { name: '4D+', distance: 4, num: 2, price: 240 },
          { name: '5', distance: 5, num: 3, price: 400 },
          { name: '6', distance: 6, num: 2, price: 500 },
          {
            name: '7',
            distance: 7,
            num: 'unlimited',
            price: 600,
            variants: [{ name: 'E', distance: 99, multiplier: 2, price: 1000 }],
          },
          { name: '2P', distance: 2, num: 1, price: 0 },
          { name: 'LP', distance: L_DISTANCE, num: 1, price: 0 },
          { name: 'P+', distance: L_DISTANCE, num: 1, price: 0 },
        ].freeze

        UPGRADE_COST_L_TO_2 = 80

        EXCHANGE_TOKENS = MAJORS.to_h { |sym, *| [sym, 0] }.freeze
        TWO_HOME_CORPORATION = 'NP'

        # 1822 private companies and hexes that 1887 does not have
        PRIVATE_TRAINS = %w[].freeze
        PRIVATE_MAIL_CONTRACTS = %w[].freeze
        PRIVATE_REMOVE_REVENUE = %w[].freeze
        PRIVATE_PHASE_REVENUE = %w[].freeze
        PRIVATE_COMPANIES_ACQUISITION = PRIVATES.to_h { |sym, *| [sym, { acquire: %i[major minor], phase: 1 }] }.freeze
        COMPANY_MTONR = nil
        COMPANY_LCDR = nil
        COMPANY_EGR = nil
        COMPANY_DOUBLE_CASH = nil
        COMPANY_GSWR = nil
        COMPANY_BER = nil
        COMPANY_LSR = nil
        COMPANY_10X_REVENUE = nil
        COMPANY_OSTH = nil
        COMPANY_LUR = nil
        COMPANY_CHPR = nil
        COMPANY_5X_REVENUE = nil
        COMPANY_HSBC = nil
        COMPANY_SHORT_NAMES = {
          **PRIVATES.to_h { |sym, name, _| [sym, "#{sym} (#{name})"] },
          **RAILROAD_MINORS.to_h { |id, *| ["M#{id}", id] },
          **MAJORS.each_with_index.to_h { |(sym, *), i| ["C#{i + 1}", "C#{i + 1} (#{sym})"] },
        }.freeze

        DOUBLE_HEX = %w[].freeze
        CARDIFF_HEX = nil
        LONDON_HEX = nil
        ENGLISH_CHANNEL_HEX = nil
        FRANCE_HEX = nil
        MERTHYR_TYDFIL_PONTYPOOL_HEX = nil
        MINOR_14_ID = nil
        PENDING_HOME_TOKENERS = [].freeze
        UPGRADEABLE_S_HEX_NAME = nil

        # Industries are already running, so an empty first stock round
        # doesn't stall the game the way it would in 1822
        GAME_END_ON_NOTHING_SOLD_IN_SR1 = false

        def company_header(company)
          return 'INDUSTRY' if company.id[0] == self.class::COMPANY_INDUSTRY_PREFIX

          super
        end

        def setup_game_specific; end

        def company_tax_haven_bundle(choice); end

        def company_tax_haven_payout(entity, per_share); end

        def num_certs_modification(_entity) = 0

        def set_private_revenues; end

        def init_round
          @log << "-- Industry auction: #{@auction_industries.map(&:name).join(', ')}"
          G1887::Round::IndustryAuction.new(self, [G1887::Step::IndustryAuction])
        end

        def next_round!
          return super unless @round.is_a?(G1887::Round::IndustryAuction)

          init_round_finished
          reorder_players_least_cash
          @round = new_stock_round
        end

        # After the industry auction, the player with the least cash goes first.
        def reorder_players_least_cash
          current_order = @players.dup
          @players.sort_by! { |p| [p.cash, current_order.index(p)] }
          @log << "-- New player order: #{@players.map { |p| "#{p.name} (#{format_currency(p.cash)})" }.join(', ')}"
        end

        def operating_round(round_num)
          Engine::Round::Operating.new(self, [
            G1822::Step::DiscardTrain,
            G1822::Step::PendingToken,
            G1887::Step::FirstTurnHousekeeping,
            G1822::Step::AcquireCompany,
            G1822::Step::SpecialChoose,
            G1822::Step::SpecialTrack,
            G1822::Step::SpecialToken,
            G1887::Step::Track,
            G1822::Step::DestinationToken,
            G1822::Step::Token,
            G1822::Step::Route,
            G1822::Step::Dividend,
            G1887::Step::BuyTrain,
            G1887::Step::MinorAcquisition,
            G1822::Step::PendingToken,
            G1822::Step::IssueShares,
          ], round_num: round_num)
        end

        def must_buy_train?(entity)
          return false if industry?(entity)

          super
        end

        attr_accessor :upgrading_industry_home

        # Industries have no tokens; their track connects from their home tile.
        def graph_for_entity(entity)
          return super unless industry?(entity)

          @industry_graph ||= Graph.new(self, home_as_token: true)
        end

        def clear_graph_for_entity(entity)
          super
          @graph.clear
          @industry_graph&.clear
        end

        def clear_graph
          super
          @industry_graph&.clear
        end

        # Only an industry may upgrade its own home tile, and it may jump
        # straight to the current phase's color.
        def upgrades_to?(from, to, special = false, selected_company: nil)
          return super unless self.class::INDUSTRY_HOMES.include?(from.hex&.id)
          return false unless @upgrading_industry_home

          colors = %i[white yellow green brown gray]
          to.label.to_s == from.label.to_s && colors.index(to.color).to_i > colors.index(from.color).to_i
        end

        def industry_home_tile(entity)
          hex_by_id(entity.coordinates).tile
        end

        def industry_target_color
          %i[brown green yellow].find { |c| @phase.tiles.include?(c) }
        end

        # Colors the home tile must go through to reach the current phase
        def industry_upgrade_colors(entity, target = industry_target_color)
          colors = self.class::INDUSTRY_TILE_COLORS
          current = colors.index(industry_home_tile(entity).color)
          return [] unless current

          colors[(current + 1)..colors.index(target)] || []
        end

        def industry_home_upgrade_cost(entity, target = industry_target_color)
          industry_upgrade_colors(entity, target).sum { |c| self.class::INDUSTRY_UPGRADE_COST[c] }
        end

        def industry_in_phase?(entity)
          industry_upgrade_colors(entity).empty?
        end

        def must_upgrade_industry_home?(entity)
          cost = industry_home_upgrade_cost(entity)
          cost.positive? && entity.cash >= cost
        end

        # The current phase's tile for the industry's home, if it is behind and
        # the industry can afford it
        def industry_home_tiles(industry)
          return [] unless must_upgrade_industry_home?(industry)

          label = industry_home_tile(industry).label.to_s
          @tiles.select { |t| t.color == industry_target_color && t.label.to_s == label }.uniq(&:name)
        end

        # The industry whose home tile `hex` is, if `entity` may work on it
        def industry_at(entity, hex)
          return nil unless hex

          entity if industry?(entity) && entity.coordinates == hex.id
        end

        def industry?(entity)
          entity&.corporation? && self.class::INDUSTRY_IDS.include?(entity.id)
        end

        def lumber?(entity)
          industry?(entity) && INDUSTRIES.find { |id, *| id == entity.id }[2] == :lumber
        end

        def orchard?(entity)
          industry?(entity) && INDUSTRIES.find { |id, *| id == entity.id }[2] == :orchard
        end

        # The industry is parred at $30, so its certificate costs $60, which
        # becomes its treasury; the rest of the bid goes to the bank.
        def float_industry!(company, player, price)
          industry = find_corporation(company)
          @log << "#{player.name} wins #{industry.name} for #{format_currency(price)}"
          share_price = @stock_market.market.first.find { |sp| sp&.price == self.class::INDUSTRY_PAR_PRICE }
          par_corporation(industry, share_price)
          @share_pool.buy_shares(player, industry.shares.first.to_bundle, allow_president_change: true)
          excess = price - industry.cash
          if excess.positive?
            player.spend(excess, @bank)
            @log << "#{player.name} pays #{format_currency(excess)} to the bank"
          end
          company.close!
          @companies.delete(company)
        end

        def remove_industry!(company, auctioned: true)
          # Also called from setup_preround, before the id lookup cache exists
          industry = @corporations.find { |c| c.id == company.id[1..] }
          company.close!
          @companies.delete(company)
          @corporations.delete(industry)
          @log << "#{industry.name} is not in this game" unless auctioned
        end

        def starting_companies
          self.class::STARTING_COMPANIES
        end

        # Yellow Seattle has separate Seattle and Ballard cities which merge
        # into a single city from green.
        def upgrade_ignore_num_cities(from)
          from.color == :yellow && from.label.to_s == 'S'
        end

        PRIVATES_IN_GAME = 12
        PRIVATE_MIN_BID = 20

        # Minors, concessions and privates are each shuffled into public stacks;
        # unlike 1822 nothing is fixed into the first bidbox. Five privates are
        # discarded unseen.
        attr_reader :auction_industries

        # Six random industries go up for auction before the first stock
        # round; the other four leave the game. This runs before init_round.
        def setup_preround
          industries = @companies.select { |c| c.id[0] == self.class::COMPANY_INDUSTRY_PREFIX }.sort_by { rand }
          @auction_industries = industries.first(self.class::INDUSTRIES_IN_AUCTION)
          industries.drop(self.class::INDUSTRIES_IN_AUCTION).each { |c| remove_industry!(c, auctioned: false) }
        end

        def setup_companies
          @companies.sort_by! { rand }
          rest = @companies.reject { |c| c.id[0] == self.class::COMPANY_INDUSTRY_PREFIX }
          minors, rest = rest.partition { |c| c.id[0] == self.class::COMPANY_MINOR_PREFIX }
          concessions, privates = rest.partition { |c| c.id[0] == self.class::COMPANY_CONCESSION_PREFIX }
          privates.pop(privates.size - self.class::PRIVATES_IN_GAME).each(&:close!)

          @companies.clear
          @companies.concat(minors, concessions, privates, @auction_industries)
          @companies.each do |c|
            c.min_price = c.id[0] == self.class::COMPANY_PRIVATE_PREFIX ? self.class::PRIVATE_MIN_BID : c.value
            c.max_price = 10_000
          end
          @company_trains = {}
        end
      end
    end
  end
end
