# frozen_string_literal: true

require_relative 'company'
require_relative 'entities'
require_relative 'map'
require_relative 'meta'
require_relative 'player'
require_relative '../base'
require_relative '../../loan'

module Engine
  module Game
    module G1892CT
      class Game < Game::Base
        include_meta(G1892CT::Meta)
        include Entities
        include Map

        attr_reader :reserved_train, :auction_items, :pending_presidents_shares, :pending_investor_corporation,
                    :loan_pool

        COMPANY_CLASS = G1892CT::Company
        PLAYER_CLASS = G1892CT::Player

        CURRENCY_FORMAT_STR = '%s L'

        BANK_CASH = :unlimited

        CERT_LIMIT = { 3 => 19, 4 => 14, 5 => 12 }.freeze

        STARTING_CASH = { 3 => 200, 4 => 150, 5 => 120 }.freeze

        CAPITALIZATION = :incremental

        MUST_SELL_IN_BLOCKS = true

        MARKET = [
          %w[90 99 109 115 124 132 141 151 180 215 260 310 375 450],
          %w[82 95p 100 106 113 121 130 139 165 200 240 285 345 415],
          %w[75 82 89 95 103 111 120 130 155 185 225 270 320],
          %w[69 75 81 87 93 100x 108 116 140 170 200 235],
          %w[64 69 74 80p 85 91 97 111 130 155 185],
          %w[59b 64 68 71 76 81 90 101 120 140],
          %w[50b 56b 62 66 70 75 83 93],
          %w[40b 50b 55b 60 64 67p 75],
          %w[30b 40b 50b 55b 60],
          %w[20b 30b 40b 50b 55b],
          %w[10b 20b 30b 40b 50b],
        ].freeze

        STOCKMARKET_COLORS = Base::STOCKMARKET_COLORS.merge(
          par: :yellow,
          par_1: :black,
          multiple_buy: :gray,
        ).freeze

        MARKET_TEXT = Base::MARKET_TEXT.merge(
          par_1: 'WWI Corp Start (Black and Grey phases)',
          multiple_buy: 'Certs not counted towards cert limit; President can buy 2 shares; move up 2 on sell out',
        ).freeze

        PHASES = [
          {
            name: 'A',
            on: '2T',
            train_limit: 4,
            tiles: [:yellow],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'B',
            on: '3T',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'C',
            on: '2+2',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'D',
            on: '3+1',
            train_limit: 3,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'E',
            on: '2D+2',
            train_limit: 2,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'F',
            on: '2+2W',
            train_limit: 2,
            tiles: %i[yellow green brown black],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'G',
            on: '5T',
            train_limit: 2,
            tiles: %i[yellow green brown black gray],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'H',
            on: '4E',
            train_limit: 2,
            tiles: %i[yellow green brown black gray],
            operating_rounds: 2,
            status: %w[can_buy_companies],
          },
          {
            name: 'I',
            on: '3D+3',
            train_limit: 2,
            tiles: %i[yellow green brown black gray],
            operating_rounds: 2,
            status: %w[can_buy_companies],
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
            distance: [{ 'nodes' => ['town'], 'pay' => 2, 'visit' => 2 },
                       { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
            price: 300,
            rusts_on: '2+2W',
            num: 3,
          },
          {
            name: '3+1',
            distance: [{ 'nodes' => ['town'], 'pay' => 1, 'visit' => 1 },
                       { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 }],
            price: 500,
            rusts_on: '3D+3',
            num: 3,
          },
          {
            name: '2D+2',
            distance: [{ 'nodes' => ['town'], 'pay' => 2, 'visit' => 2 },
                       { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2, 'multiplier' => 2 }],
            price: 500,
            rusts_on: '5T',
            num: 2,
          },
          {
            name: '2+2W',
            distance: [{ 'nodes' => ['town'], 'pay' => 2, 'visit' => 2 },
                       { 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 2 }],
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
            distance: [{ 'nodes' => %w[city offboard], 'pay' => 4, 'visit' => 4 },
                       { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
            price: 850,
            num: 2,
          },
          {
            name: '3D+3',
            distance: [{ 'nodes' => ['town'], 'pay' => 3, 'visit' => 3 },
                       { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3, 'multiplier' => 2 }],
            price: 1000,
            num: 20,
          },
          {
            name: '2P',
            distance: 2,
            price: 0,
            num: 1,
            extra: true,
          },
        ].freeze

        HOME_TOKEN_TIMING = :operating_round

        TILE_LAYS = [{ lay: true, upgrade: true }, { lay: true, upgrade: :not_if_upgraded }].freeze

        SELL_AFTER = :first

        SELL_BUY_ORDER = :sell_buy

        GAME_END_CHECK = { final_phase: :one_more_full_or_set }.freeze
        GAME_END_DESCRIPTION_REASON_MAP_TEXT = Base::GAME_END_DESCRIPTION_REASON_MAP_TEXT.merge(
          final_phase: 'First I train was purchased',
        ).freeze

        INVESTOR_TYPE = :investor
        INVESTOR_SYM_PREFIX = 'INV-'
        INVESTOR_NAME_PREFIX = 'Investor: '

        PERMANENT_TRAIN_COMPANY = '2PT'
        PERMANENT_TRAIN = '2P'
        TRAIN_RESERVE_COMPANY = '3TR'
        RESERVABLE_TRAINS = %w[3T 3+1].freeze
        TRAIN_PRIVATES_PHASE_COLOR = :brown
        WWI_PHASE_COLOR = :black
        WWI_PAR_TYPE = :par_1
        EXPRESS_TRAINS = %w[4E].freeze
        MULTIPLE_BUY_PRESIDENT_SHARES = 2
        AUCTION_SLOTS = 4
        BID_MULTIPLE = 5
        SHARE_AUCTION_MIN_PERCENT_OF_CMV = 150
        AUCTIONABLE_HOLDING_PERCENT = 60
        MULTIPLE_BUY_SOLD_OUT_MOVES = 2
        INVESTOR_SHARE_OPTIONS = [0, 1, 2, 3].freeze
        LOAN_TABLE = [[5, 4], [10, 4], [15, 6], [20, 6], [30, 5], [40, 5], [50, 20]].freeze
        VOLUNTARY_LOAN_LIMITS = { yellow: 5, green: 7, brown: 8, black: 5, gray: 10 }.freeze
        PLAYER_LOAN_LIMIT = 10
        LOAN_MARGINS = [[1, 0], [3, 2], [5, 4], [8, 7], [11, 10]].freeze
        MAX_LOANS_PER_TURN = 5
        LOAN_VALUE = 100
        BOM = 'BoM'
        BOM_STARTING_PRICE = 90

        def setup_preround
          setup_privates
        end

        def setup_privates
          @companies.reject { |company| investor?(company) }.each { |company| company.owner = @bank }
        end

        def setup
          @depot.remove_train(permanent_train)
          @reserved_train = nil
          @auction_items = []
          @pending_presidents_shares = []
          @pending_investor_corporation = nil
          @auctioned_items = false
          @wwi = false
          setup_bom
        end

        def setup_bom
          @loan_pool = Array.new(bom_loan_count) { |id| Loan.new(id, loan_value) }
          bom.ipoed = true
          bom.capitalization = :full
          par_corporation(bom, @stock_market.market.first.find { |sp| sp.price == self.class::BOM_STARTING_PRICE })
        end

        def bom
          @bom ||= corporation_by_id(self.class::BOM)
        end

        def permanent_train_company
          @permanent_train_company ||= company_by_id(self.class::PERMANENT_TRAIN_COMPANY)
        end

        def permanent_train
          @permanent_train ||= @depot.trains.find { |train| train.name == self.class::PERMANENT_TRAIN }
        end

        def train_reserve_company
          @train_reserve_company ||= company_by_id(self.class::TRAIN_RESERVE_COMPANY)
        end

        def train_privates_phase?
          @phase.tiles.include?(self.class::TRAIN_PRIVATES_PHASE_COLOR)
        end

        def after_buy_company(player, company, price)
          super
          reserve_train! if company == train_reserve_company
        end

        def after_sell_company(buyer, company, _price, _seller)
          return unless buyer.corporation?

          convert_permanent_train! if company == permanent_train_company && train_privates_phase?
          return unless company == train_reserve_company

          if reserved_train_available?
            deliver_reserved_train!(buyer)
          else
            @log << "#{buyer.name} holds the reserved #{@reserved_train.name} train until its phase arrives"
          end
        end

        def after_phase_change(_name)
          return unless @phase

          declare_wwi! if wwi_phase?
          deliver_reserved_train!(train_reserve_company.owner) if reserved_train_due?
          return unless train_privates_phase?

          convert_permanent_train! if !permanent_train_company.closed? && permanent_train_company.owner&.corporation?
          close_train_reserve! if !train_reserve_company.closed? && train_reserve_company.owner == @bank
        end

        def rust_trains!(train, entity)
          super
          close_train_reserve! if @reserved_train&.rusted
        end

        def reserve_train!
          name = self.class::RESERVABLE_TRAINS.find { |n| @depot.upcoming.any? { |train| train.name == n } }
          return unless name

          @reserved_train = @depot.upcoming.find { |train| train.name == name }
          @depot.remove_train(@reserved_train)
          @log << "#{train_reserve_company.name} reserves a #{name} train"
        end

        def reserved_train_available?
          return true unless @reserved_train

          phase = @phase.phases.find { |p| p[:on] == @reserved_train.name }
          !phase || @phase.available?(phase[:name])
        end

        def reserved_train_due?
          !train_reserve_company.closed? && train_reserve_company.owner&.corporation? && reserved_train_available?
        end

        def deliver_reserved_train!(corporation)
          train = @reserved_train
          close_train_reserve!
          return unless train

          buy_train(corporation, train, :free)
          @log << "#{corporation.name} receives the reserved #{train.name} train"
        end

        def close_train_reserve!
          @reserved_train = nil
          train_reserve_company.close!
          @log << "#{train_reserve_company.name} closes"
        end

        def convert_permanent_train!
          corporation = permanent_train_company.owner
          permanent_train_company.close!
          buy_train(corporation, permanent_train, :free)
          permanent_train.buyable = false
          @log << "#{permanent_train_company.name} becomes a permanent #{permanent_train.name} train "\
                  "for #{corporation.name}"
        end

        def revenue_for(route, stops)
          super + hex_bonus_revenue(route, stops) + express_end_revenue(route)
        end

        def express_train?(train)
          self.class::EXPRESS_TRAINS.include?(train.name)
        end

        def express_end?(stop)
          stop.city? || stop.offboard?
        end

        def check_distance(route, visits, train = nil)
          super
          train ||= route.train
          return if !express_train?(train) || visits.empty?
          return if express_end?(visits.first) && express_end?(visits.last)

          raise GameError, "#{train.name} train route must start and end in a city or offboard"
        end

        def check_auto_router_routes(routes)
          check_home_station(routes)
        end

        def check_home_station(routes)
          return if routes.empty?

          home = home_station(routes.first.corporation)
          return if !home || routes.any? { |route| route.visited_stops.include?(home) }

          raise GameError, 'At least one train must run to or through the home station'
        end

        def home_station(corporation)
          corporation.tokens.first&.city
        end

        def express_end_revenue(route)
          return 0 unless express_train?(route.train)

          visits = route.visited_stops
          return 0 if visits.size < 2

          visits.first.route_revenue(route.phase, route.train) + visits.last.route_revenue(route.phase, route.train)
        end

        def hex_bonus_revenue(route, stops)
          hex_ids = stops.map { |stop| stop.hex.id }.uniq
          route.corporation.companies.sum do |company|
            ability = abilities(company, :hex_bonus)
            ability ? hex_ids.count { |id| ability.hexes.include?(id) } * ability.amount : 0
          end
        end

        def game_companies
          super + investor_companies
        end

        def investor_companies
          game_corporations.reject { |corporation| corporation[:sym] == self.class::BOM }.map do |corporation|
            {
              sym: "#{self.class::INVESTOR_SYM_PREFIX}#{corporation[:sym]}",
              name: "#{self.class::INVESTOR_NAME_PREFIX}#{corporation[:name]}",
              value: 0,
              type: self.class::INVESTOR_TYPE,
              meta: { corporation: corporation[:sym] },
            }
          end
        end

        def investor?(company)
          company.type == self.class::INVESTOR_TYPE
        end

        def investor_corporation(company)
          corporation_by_id(company.meta[:corporation])
        end

        def company_available?(company)
          investor?(company) || phase_color_available?(company.type)
        end

        def corporation_available?(corporation)
          corporation == bom || phase_color_available?(corporation.type)
        end

        def phase_color_available?(color)
          @phase.tiles.include?(color)
        end

        def can_par?(corporation, parrer)
          corporation_available?(corporation) && super
        end

        def buyable_bank_owned_companies
          super.select { |company| company_available?(company) }
        end

        def auction_slots
          self.class::AUCTION_SLOTS
        end

        def auction_slot_free?
          @auction_items.size < auction_slots
        end

        def auction_item_for(target)
          @auction_items.find { |item| item.target == target }
        end

        def auction_slot_number(item)
          @auction_items.index(item) + 1
        end

        def auction_bid_str(target)
          return unless (item = auction_item_for(target))

          "Bid: #{format_currency(item.price)} ##{auction_slot_number(item)} (#{item.high_bidder.name})"
        end

        def status_str(corporation)
          auction_bid_str(corporation)
        end

        def company_status_str(company)
          auction_bid_str(company)
        end

        def auctionable_company?(company)
          !investor?(company) && buyable_bank_owned_companies.include?(company) && !auction_item_for(company)
        end

        def auctionable_presidents_share?(corporation)
          !corporation.ipoed && corporation_available?(corporation) && !auction_item_for(corporation)
        end

        def auctionable_share?(corporation, bidder)
          corporation != bom && corporation.ipoed && !auction_item_for(corporation) && !!auction_share_seller(corporation, bidder)
        end

        def auction_share_seller(corporation, bidder)
          @players.find do |player|
            player != bidder && player.percent_of(corporation) > self.class::AUCTIONABLE_HOLDING_PERCENT
          end
        end

        def min_auction_bid(target)
          return round_up_to_bid_multiple(target.value) if target.company?
          return min_presidents_share_bid(target) unless target.ipoed

          round_up_to_bid_multiple(target.share_price.price * self.class::SHARE_AUCTION_MIN_PERCENT_OF_CMV / 100.0)
        end

        def min_presidents_share_bid(corporation)
          round_up_to_bid_multiple(available_par_prices.map(&:price).min * corporation.presidents_share.num_shares)
        end

        def bid_multiple
          self.class::BID_MULTIPLE
        end

        def valid_bid_amount?(price)
          (price % bid_multiple).zero?
        end

        def round_up_to_bid_multiple(amount)
          (amount.to_f / bid_multiple).ceil * bid_multiple
        end

        def committed_cash(player)
          (@auction_items + @pending_presidents_shares).sum { |item| item.high_bidder == player ? item.price : 0 }
        end

        def available_cash(player)
          player.cash - committed_cash(player)
        end

        def place_auction_item!(bid)
          target = bid.company || bid.corporation
          item =
            if target.company? || !target.ipoed
              G1892CT::AuctionItem.new(target)
            else
              seller = auction_share_seller(target, bid.entity)
              share = seller.shares_of(target).reject(&:president).first
              G1892CT::AuctionItem.new(target, share: share, seller: seller)
            end
          item.add_bid(bid)
          @auction_items << item
          @log << "#{bid.entity.name} places #{item.name} in auction slot #{@auction_items.size} "\
                  "with an initial bid of #{format_currency(bid.price)}"
        end

        def start_auction_round!
          @auctioned_items = !@auction_items.empty?
        end

        def overbid_auction_item!(item, bid)
          outbid = item.high_bidder
          item.add_bid(bid)
          @log << "#{bid.entity.name} bids #{format_currency(bid.price)} on #{item.name} "\
                  "in auction slot #{auction_slot_number(item)}, outbidding #{outbid.name}"
        end

        def close_auctions!
          items = @auction_items
          @auction_items = []
          items.each { |item| close_auction!(item) }
        end

        def close_auction!(item)
          if item.company?
            sell_auctioned_company!(item)
          elsif item.presidents_share?
            @pending_presidents_shares << item
            @log << "#{item.high_bidder.name} wins #{item.name} for #{format_currency(item.price)}"
          else
            sell_auctioned_share!(item)
          end
        end

        def sell_auctioned_company!(item)
          company = item.target
          winner = item.high_bidder
          company.owner&.companies&.delete(company)
          company.owner = winner
          winner.companies << company
          winner.spend(item.price, @bank)
          @log << "#{winner.name} wins #{company.name} for #{format_currency(item.price)}"
          after_buy_company(winner, company, item.price)
        end

        def sell_auctioned_share!(item)
          winner = item.high_bidder
          share = item.seller.shares_of(item.target).find { |s| !s.president && s.percent == item.share.percent }
          @log << "#{winner.name} wins #{item.name} for #{format_currency(item.price)}"
          @share_pool.transfer_shares(share.to_bundle, winner, spender: winner, receiver: item.seller, price: item.price)
        end

        def sells_auctioned_share?(seller, bundle)
          corporation = bundle.corporation
          item = auction_item_for(corporation)
          return false if !item || item.seller != seller

          held = seller.shares_of(corporation).count { |share| !share.president }
          held - bundle.shares.count { |share| !share.president } < 1
        end

        def auction_par_prices(corporation, price)
          num_shares = corporation.presidents_share.num_shares
          available_par_prices.select { |share_price| share_price.price * num_shares <= price }
        end

        def start_corporation!(item, share_price)
          corporation = item.target
          winner = item.high_bidder
          @pending_presidents_shares.delete(item)
          par_corporation(corporation, share_price)
          corporation.ipoed = true
          @log << "#{winner.name} pars #{corporation.name} at #{format_currency(share_price.price)}"
          @share_pool.transfer_shares(corporation.presidents_share.to_bundle, winner,
                                      spender: winner, receiver: corporation, price: item.price)
          @log << "#{winner.name} becomes the president of #{corporation.name}; "\
                  "#{corporation.name} receives #{format_currency(item.price)}"
          after_par(corporation)
          return @log << "WWI: #{corporation.name} starts without an Investor Private" if wwi_phase?

          @pending_investor_corporation = corporation
        end

        def investor_company(corporation)
          @companies.find { |company| investor?(company) && investor_corporation(company) == corporation }
        end

        def investor_share_options(corporation)
          treasury_shares = corporation.shares_of(corporation).count { |share| !share.president }
          self.class::INVESTOR_SHARE_OPTIONS.select { |num_shares| num_shares <= treasury_shares }
        end

        def start_investor!(corporation, num_shares)
          @pending_investor_corporation = nil
          return @log << "#{corporation.owner.name} starts #{corporation.name} without an Investor Private" if num_shares.zero?

          company = investor_company(corporation)
          shares = corporation.shares_of(corporation).reject(&:president).first(num_shares)
          amount = corporation.par_price.price * num_shares
          @share_pool.transfer_shares(ShareBundle.new(shares), company)
          @bank.spend(amount, corporation)
          company.value = amount
          company.owner = @bank
          @log << "#{company.name} starts in the Bank Pool with #{num_shares * shares.first.percent}% of "\
                  "#{corporation.name}; #{corporation.name} receives #{format_currency(amount)}"
        end

        def multiple_buy_president_shares
          self.class::MULTIPLE_BUY_PRESIDENT_SHARES
        end

        def sold_out_stock_movement(corporation)
          moves = corporation.share_price.buy_multiple? ? self.class::MULTIPLE_BUY_SOLD_OUT_MOVES : 1
          moves.times { @stock_market.move_up(corporation) }
        end

        def redeemable_shares(entity)
          return [] unless entity.corporation?

          bundles_for_corporation(share_pool, entity).select do |bundle|
            bundle.num_shares == 1 && entity.cash >= bundle.price
          end
        end

        def loan_table
          self.class::LOAN_TABLE
        end

        def bom_loan_count
          loan_table.sum(&:last)
        end

        def bom_loans_taken
          bom_loan_count - @loan_pool.size
        end

        def loan_value(_entity = nil)
          self.class::LOAN_VALUE
        end

        def prime_rate_index
          remaining = bom_loans_taken
          loan_table.index { |bucket| (remaining -= bucket.last) <= 0 } || (loan_table.size - 1)
        end

        def prime_rate
          loan_table[prime_rate_index].first
        end

        def interest_prime_rate
          return prime_rate unless wwi?

          loan_table[[prime_rate_index + 1, loan_table.size - 1].min].first
        end

        def wwi?
          @wwi
        end

        def wwi_phase?
          @phase.tiles.last == self.class::WWI_PHASE_COLOR
        end

        def wwi_par_available?
          @phase.tiles.include?(self.class::WWI_PHASE_COLOR)
        end

        def available_par_prices
          @stock_market.par_prices.reject do |share_price|
            share_price.type == self.class::WWI_PAR_TYPE && !wwi_par_available?
          end
        end

        def declare_wwi!
          @wwi = true
          @log << '-- WWI: the BoM CMV moves one step left, and interest in the next Bank Round '\
                  'is charged at Prime one step up --'
          move_bom_price!(:left, 1)
        end

        def start_wwi_bank_round!
          @log << "WWI: interest is charged at #{interest_prime_rate}% instead of the #{prime_rate}% Prime"
        end

        def end_wwi!
          return unless wwi?

          @wwi = false
          @log << "WWI: war is over, interest rate reverted to the #{prime_rate}% Prime"
        end

        def wwi_status
          return unless wwi?

          "WWI: interest is charged at #{interest_prime_rate}% (Prime one step up from #{prime_rate}%)."
        end

        def bank_of_money_notice
          'WWI' if wwi?
        end

        def prime_rate_changes
          index = prime_rate_index
          changes = []

          if index.positive?
            repaid = bom_loans_taken - loan_table.first(index).sum(&:last)
            changes << [:repaid, repaid, loan_table[index - 1].first]
          end
          if index < loan_table.size - 1
            taken = loan_table.first(index + 1).sum(&:last) - bom_loans_taken + 1
            changes << [:taken, taken, loan_table[index + 1].first]
          end

          changes
        end

        def loan_table_rows
          bucket_end = 0
          loan_table.map do |bucket|
            rate, size = bucket
            bucket_end += size
            [rate, [[bucket_end - bom_loans_taken, 0].max, size].min, size]
          end
        end

        def voluntary_loan_limit
          [self.class::VOLUNTARY_LOAN_LIMITS[@phase.tiles.last], player_loan_limit].min
        end

        def player_loan_limit
          self.class::PLAYER_LOAN_LIMIT
        end

        def loan_margins
          self.class::LOAN_MARGINS
        end

        def loan_margin(loan_count)
          tier = loan_margins.reverse.find { |margin_tier| loan_count >= margin_tier.first }
          tier ? tier.last : 0
        end

        def player_loan_margin(player)
          loan_margin(player.loans.size)
        end

        def player_interest_rate(player)
          interest_prime_rate + player_loan_margin(player)
        end

        def loan_margin_rows
          loan_margins.map.with_index do |tier, index|
            next_tier = loan_margins[index + 1]
            [tier.first, next_tier && (next_tier.first - 1), tier.last]
          end
        end

        def max_loans_per_turn(player)
          [[self.class::MAX_LOANS_PER_TURN, @loan_pool.size, voluntary_loan_limit - player.loans.size].min, 0].max
        end

        def take_loans!(player, count)
          taken = @loan_pool.pop(count)
          player.loans.concat(taken)
          amount = taken.sum(&:amount)
          @bank.spend(amount, player)
          @log << "#{player.name} takes #{count} loan#{count == 1 ? '' : 's'} from the #{bom.name} "\
                  "and receives #{format_currency(amount)}"
        end

        def can_take_emergency_loan?(player)
          !@loan_pool.empty? && player.loans.size < player_loan_limit
        end

        def player_interest_owed(player)
          rate = player_interest_rate(player)
          player.loans.sum { |loan| (loan.amount * rate / 100.0).floor }
        end

        def interest_description(player)
          count = player.loans.size
          "#{count} loan#{count == 1 ? '' : 's'} at #{interest_prime_rate}%+#{player_loan_margin(player)}%"
        end

        def pay_interest!(player, amount)
          player.spend(amount, bom)
          @log << "#{player.name} pays #{format_currency(amount)} interest to the #{bom.name}"
        end

        def bankrupt_on_interest!(player, owed)
          paid = player.cash
          player.spend(paid, bom) if paid.positive?
          declare_bankrupt(player)
          @log << "#{player.name} cannot pay #{format_currency(owed)} interest, pays #{format_currency(paid)} "\
                  "to the #{bom.name} and is bankrupt"
        end

        def can_go_bankrupt?(player, corporation)
          step = @round.active_step
          return step.can_go_bankrupt?(player) if step.is_a?(G1892CT::Step::CollectInterest)

          super && !can_take_emergency_loan?(player)
        end

        def bom_dividend
          (bom.cash / 20.0).floor * 10
        end

        def pay_bom_dividend!
          collected = bom.cash
          dividend = bom_dividend
          @log << "#{bom.name} collected #{format_currency(collected)} interest and pays a dividend of "\
                  "#{format_currency(dividend)} (#{format_currency((dividend / 10.0).floor)} per share)"
          bom.player_share_holders.each do |holder, percent|
            amount = (dividend * percent / 100.0).floor
            next unless amount.positive?

            bom.spend(amount, holder)
            @log << "#{holder.name} receives #{format_currency(amount)}"
          end
          if bom.cash.positive?
            @log << "#{bom.name} returns #{format_currency(bom.cash)} to #{@bank.name}"
            bom.spend(bom.cash, @bank)
          end
          move_bom!(collected)
          end_game!(:bankrupt) if @players.any?(&:bankrupt)
        end

        def repay_loans!(player, count)
          repaid = player.loans.pop(count)
          amount = repaid.sum(&:amount)
          player.spend(amount, @bank)
          @loan_pool.concat(repaid)
          @log << "#{player.name} repays #{count} loan#{count == 1 ? '' : 's'} to the #{bom.name} "\
                  "for #{format_currency(amount)}"
        end

        def player_value(player)
          super - player.loans.sum(&:amount)
        end

        def can_dump_bundle?(seller, bundle)
          bundle.corporation == bom || bundle.can_dump?(seller)
        end

        def check_sale_timing(entity, bundle)
          @round.is_a?(G1892CT::Round::Bank) || super
        end

        def bom_price_change(interest)
          price = bom.share_price.price
          return [:left, 1] if interest < price / 2.0
          return [:right, 2] if interest >= price * 2
          return [:right, 1] if interest >= price

          [nil, 0]
        end

        def move_bom!(interest)
          move_bom_price!(*bom_price_change(interest))
        end

        def move_bom_price!(direction, times)
          old_price = bom.share_price
          times.times { direction == :right ? @stock_market.move_right(bom) : @stock_market.move_left(bom) }
          bom.par_price = bom.share_price
          log_share_price(bom, old_price)
        end

        def sold_out_increase?(corporation)
          corporation != bom && super
        end

        def corporation_view(corporation)
          'bank_of_money' if corporation == bom
        end

        def ipo_name(entity = nil)
          entity == bom ? 'Treasury' : super
        end

        def market_share_limit(corporation = nil)
          corporation == bom ? 100 : super
        end

        def sell_shares_and_change_price(bundle, allow_president_change: true, swap: nil, movement: nil)
          return sell_shares_to_bom!(bundle) if bundle.corporation == bom

          super
        end

        def sell_shares_to_bom!(bundle)
          seller = bundle.owner
          price = bundle.price
          @log << "#{seller.name} sells #{bundle.percent}% of #{bom.name} to the #{ipo_name(bom)} "\
                  "and receives #{format_currency(price)}"
          @share_pool.transfer_shares(bundle, bom, spender: @bank, receiver: seller, price: price,
                                                   allow_president_change: false)
        end

        def stock_round_corporations
          sorted_corporations.reject(&:closed?).select { |c| c.ipoed || corporation_available?(c) }
        end

        def player_card_rows(player)
          ["Loans #{player.loans.size}/#{voluntary_loan_limit}",
           "#{interest_prime_rate}%+#{player_loan_margin(player)}%=#{player_interest_rate(player)}%"]
        end

        def stock_round
          G1892CT::Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            Engine::Step::Exchange,
            Engine::Step::SpecialTrack,
            G1892CT::Step::BuySellParShares,
          ])
        end

        def init_round
          new_loan_round
        end

        def new_loan_round
          if wwi_phase?
            @log << 'WWI: no Loan Round during the Black phase'
            return new_stock_round
          end

          @log << "-- #{round_description('Loan', 1)} --"
          @round_counter += 1
          loan_round
        end

        def loan_round
          G1892CT::Round::Loan.new(self, [G1892CT::Step::TakeLoans])
        end

        def new_auction_round
          @log << "-- #{round_description('Auction', 1)} --"
          @round_counter += 1
          auction_round
        end

        def auction_round
          G1892CT::Round::Auction.new(self, [
            G1892CT::Step::AuctionBid,
            G1892CT::Step::InvestorSize,
            G1892CT::Step::AuctionPar,
          ])
        end

        def new_bank_round
          @log << "-- #{round_description('Bank', 1)} --"
          @round_counter += 1
          start_wwi_bank_round! if wwi?
          bank_round
        end

        def round_end
          G1892CT::Round::Bank
        end

        def final_or_in_set?(round)
          round.is_a?(G1892CT::Round::Bank)
        end

        def game_ending_description
          reason = game_ending_reason
          return unless reason

          text = self.class::GAME_END_DESCRIPTION_REASON_MAP_TEXT[reason]
          return text if @finished

          "#{text} : #{game_ending_after_text(reason)}"
        end

        def game_ending_reason
          return @game_end_reason if @finished
          return :bankrupt if @players.any?(&:bankrupt)

          game_end_check&.first
        end

        def game_ending_after_text(reason)
          return "Game ends after this BR's dividend" if reason == :bankrupt

          "Game ends after BR #{@final_turn}"
        end

        def bank_round
          G1892CT::Round::Bank.new(self, [G1892CT::Step::CollectInterest, G1892CT::Step::RepayLoans])
        end

        def next_round!
          @round =
            case @round
            when G1892CT::Round::Loan
              reorder_players(:after_last_to_act) if @round.last_to_act
              new_stock_round
            when G1892CT::Round::Bank
              end_wwi!
              @turn += 1
              new_loan_round
            when Engine::Round::Stock
              reorder_players
              new_auction_round
            when G1892CT::Round::Auction
              if @auctioned_items
                @log << 'Items were auctioned in the Auction Round => Loan Round'
                new_loan_round
              else
                @log << 'No items were auctioned in the Auction Round => Operating Rounds'
                @operating_rounds = @phase.operating_rounds
                new_operating_round
              end
            when Engine::Round::Operating
              or_round_finished
              if @round.round_num < @operating_rounds
                new_operating_round(@round.round_num + 1)
              else
                or_set_finished
                new_bank_round
              end
            end
        end

        def operating_round(round_num)
          Engine::Round::Operating.new(self, [
            G1892CT::Step::Bankrupt,
            Engine::Step::BuyCompany,
            Engine::Step::DiscardTrain,
            G1892CT::Step::Track,
            Engine::Step::Token,
            G1892CT::Step::Route,
            G1892CT::Step::Dividend,
            G1892CT::Step::BuyTrain,
            G1892CT::Step::RedeemShares,
            [Engine::Step::BuyCompany, { blocks: true }],
          ], round_num: round_num)
        end
      end
    end
  end
end
