# frozen_string_literal: true

require_relative 'meta'
require_relative 'entities'
require_relative 'map'
require_relative '../base'
require_relative 'step/buy_sell_par_shares'
require_relative 'step/company_pending_par'
require_relative 'step/dividend'
require_relative 'step/repay_bond'
require_relative 'step/stock_buyback'

module Engine
  module Game
    module G1862UsaCanada
      class Game < Game::Base
        include_meta(G1862UsaCanada::Meta)
        include Entities
        include Map

        CORP_GROUPS = {
          1 => %w[NYH NYC CP],
          2 => %w[CPR UP ATS SP],
          3 => %w[NP CN TP ORN WP GMO],
        }.freeze

        CORP_BONUSES = {
          'CP' => [
            { hexes: %w[E25],          cash: 100, route_bonus: 30,  name: 'Toronto'     },
            { hexes: %w[B20],          cash: 200, route_bonus: 60,  name: 'Thunder Bay' },
            { hexes: %w[B2 D2 G3 I5], cash: 300, route_bonus: 100, name: 'V/P/S/L' },
          ],
          'NYH' => [
            { hexes: %w[F20],          cash: 100, route_bonus: 30,  name: 'Chicago'     },
            { hexes: %w[K19],          cash: 200, route_bonus: 60,  name: 'New Orleans' },
          ],
          'CPR' => [
            { hexes: %w[F14],          cash: 100, route_bonus: 30,  name: 'Omaha'       },
          ],
          'UP' => [
            { hexes: %w[K19],          cash: 100, route_bonus: 30,  name: 'New Orleans' },
            { hexes: %w[J10],          cash: 200, route_bonus: 60,  name: 'El Paso'     },
          ],
          'ATS' => [
            { hexes: %w[B2 D2 G3 I5], cash: 200, route_bonus: 60, name: 'V/P/S/L' },
          ],
          'NP' => [
            { hexes: %w[F20], cash: 100, route_bonus: 30, name: 'Chicago' },
          ],
          'CN' => [
            { hexes: %w[B2 D2 G3 I5], cash: 100, route_bonus: 30, name: 'V/P/S/L' },
            { hexes: %w[B10], cash: 200, route_bonus: 60, name: 'Regina' },
          ],
        }.freeze

        SLC_HEX                        = 'G9'.freeze
        SLC_CORPS                      = %w[CPR UP].freeze
        SLC_ROUTE_BONUS                = 30
        SLC_ROUTE_BONUS_SOC            = 15
        GOLDEN_SPIKE_SHAREHOLDER_BONUS = 50

        CLOSE_ON_FLOATED         = { 'CPR' => 'SOC', 'UP' => 'SOC', 'NYH' => 'NHSC' }.freeze
        CLOSE_ON_FIRST_DIVIDEND  = { 'WP' => 'PSC', 'NYC' => 'FNY' }.freeze

        CURRENCY_FORMAT_STR = '$%s'

        BANK_CASH = 12_000

        CERT_LIMIT = { 3 => 27, 4 => 22, 5 => 18, 6 => 15, 7 => 13 }.freeze

        STARTING_CASH = { 3 => 750, 4 => 600, 5 => 500, 6 => 440, 7 => 400 }.freeze

        TRACK_RESTRICTION = :permissive
        SELL_BUY_ORDER    = :sell_buy

        MARKET_SHARE_LIMIT = 100

        SELL_MOVEMENT = :down_per_10
        POOL_SHARE_DROP = :down_block

        MUST_BUY_TRAIN = :never

        HOME_TOKEN_TIMING = :operate

        CAPITALIZATION = :full
        SHOW_SHARE_PERCENT_OWNERSHIP = true

        MARKET = [
          ['', '', '85', '92', '100p', '110', '120', '132', '146', '162', '180', '200', '225', '250', '280', '310',
           '340e', '370e'],
          ['', '70', '80', '85', '92p', '100', '110', '120', '132', '146', '162', '180', '200', '225', '250', '280',
           '315e', '350e'],
          %w[55 65 75 80 85p 92 100 110 120 132 146 162 180 200 225 250],
          %w[50 60 70 75 80p 85 92 100 110 120 132 146 162 180],
          %w[45 55 65 70 75p 80 85 92 100 110 120 132],
          %w[40 50 60 65 70p 75 80 85 92 100],
          %w[35 45 55 62 68 72 75 80],
          %w[30 40 50 60 65 70],
          %w[25 35 45 55],
          %w[20 30],
        ].freeze

        MARKET_TEXT = Base::MARKET_TEXT.merge(
          par: 'Valid par price',
          endgame: 'Stock price reaches this cell; game ends after current OR set'
        ).freeze

        STOCKMARKET_COLORS = Base::STOCKMARKET_COLORS.merge(
          par: :yellow,
          endgame: :orange
        ).freeze

        YELLOW_TILE_LAY = [{ lay: true, upgrade: false }].freeze
        TWO_TILE_LAYS = [
          { lay: true, upgrade: true },
          { lay: :not_if_upgraded, upgrade: false },
        ].freeze

        STATUS_TEXT = Base::STATUS_TEXT.merge(
          'two_tile_lays' => ['Two tile lays', 'Corporations may lay 2 yellow tiles OR 1 upgrade tile per OR']
        ).freeze

        PHASES = [
          {
            name: '2',
            train_limit: 4,
            tiles: [:yellow],
            operating_rounds: 1,
          },
          {
            name: '3',
            on: '3',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: ['two_tile_lays'],
          },
          {
            name: '4',
            on: '4',
            train_limit: 3,
            tiles: %i[yellow green],
            operating_rounds: 2,
            status: ['two_tile_lays'],
          },
          {
            name: '5',
            on: '5',
            train_limit: 2,
            tiles: %i[yellow green brown],
            operating_rounds: 3,
            status: ['two_tile_lays'],
          },
          {
            name: '6',
            on: '6',
            train_limit: 2,
            tiles: %i[yellow green brown],
            operating_rounds: 3,
            status: ['two_tile_lays'],
          },
          {
            name: '7',
            on: '7',
            train_limit: 2,
            tiles: %i[yellow green brown gray],
            operating_rounds: 3,
            status: ['two_tile_lays'],
          },
          {
            name: '8',
            on: '8',
            train_limit: 2,
            tiles: %i[yellow green brown gray],
            operating_rounds: 3,
            status: ['two_tile_lays'],
          },
        ].freeze

        TRAINS = [
          {
            name: '2',
            distance: 2,
            price: 100,
            rusts_on: '4',
            num: 7,
            variants: [
              { name: '2E', distance: [{ 'nodes' => %w[city offboard town], 'pay' => 2, 'visit' => 999 }], price: 150 },
            ],
          },
          {
            name: '3',
            distance: 3,
            price: 200,
            rusts_on: '6',
            num: 6,
            variants: [
              { name: '3E', distance: [{ 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 999 }], price: 300 },
            ],
          },
          {
            name: '4',
            distance: 4,
            price: 300,
            rusts_on: '8',
            num: 5,
            variants: [
              { name: '4E', distance: [{ 'nodes' => %w[city offboard town], 'pay' => 4, 'visit' => 999 }], price: 400 },
            ],
          },
          {
            name: '5',
            distance: 5,
            price: 550,
            num: 4,
            variants: [
              { name: '5E', distance: [{ 'nodes' => %w[city offboard town], 'pay' => 5, 'visit' => 999 }], price: 700 },
            ],
          },
          {
            name: '6',
            distance: 6,
            price: 650,
            num: 3,
            variants: [
              { name: '6E', distance: [{ 'nodes' => %w[city offboard town], 'pay' => 6, 'visit' => 999 }], price: 800 },
            ],
          },
          {
            name: '7',
            distance: 7,
            price: 750,
            num: 2,
            variants: [
              { name: '7E', distance: [{ 'nodes' => %w[city offboard town], 'pay' => 7, 'visit' => 999 }], price: 900 },
            ],
          },
          { name: '8', distance: 999, price: 900, num: 'unlimited' },
        ].freeze

        GAME_END_CHECK = { bank: :full_or, stock_market: :full_or }.freeze

        def setup
          @bonus_state = {}
          CORP_BONUSES.each do |sym, bonuses|
            bonuses.each_index { |i| @bonus_state[[sym, i]] = :unactivated }
          end
          @slc_connected = {}
          @slc_bonus_paid = false
          @corp_bonds = {}
          @buyback_done = {}
          setup_ipo_shares
        end

        def setup_ipo_shares
          @corporations.each do |corporation|
            corporation.ipo_owner = @bank
            @share_pool.transfer_shares(ShareBundle.new(corporation.shares_of(corporation)), @bank,
                                        price: 0, allow_president_change: false)
          end
        end

        def shares
          super + @bank.shares
        end

        def new_auction_round
          Engine::Round::Auction.new(self, [
            G1862UsaCanada::Step::CompanyPendingPar,
            Engine::Step::WaterfallAuction,
          ])
        end

        def nhsc_par_locked?(corporation)
          nhsc = company_by_id('NHSC')
          corporation&.id == 'NYH' && nhsc && !nhsc.closed?
        end

        def nhsc_par_prices
          @stock_market.par_prices.select { |p| p.price == 100 }
        end

        def bond?(corporation)
          bond_amount(corporation).positive?
        end

        def bond_amount(corporation)
          @corp_bonds[corporation.id] || 0
        end

        def buyback_done?(corporation)
          @buyback_done.key?(corporation.id)
        end

        def buyback_half_price(corporation)
          (corporation.share_price.price.to_f / 2).ceil
        end

        def buyback_bond_amount(corporation)
          (buyback_half_price(corporation) * 10).ceil(-2)
        end

        def buyback_bond_options(corporation)
          min_bond = [(buyback_half_price(corporation) * 10) - corporation.cash, 0].max.ceil(-2)
          (min_bond..buyback_bond_amount(corporation)).step(100).to_a
        end

        def record_bond!(corporation, amount)
          return if buyback_done?(corporation)
          raise GameError, "Invalid bond amount #{amount}" unless buyback_bond_options(corporation).include?(amount)

          director = corporation.owner
          @bank.spend(amount, corporation) if amount.positive?
          @corp_bonds[corporation.id]   = amount
          @buyback_done[corporation.id] = director
          @log << if amount.positive?
                    "#{corporation.name} takes a #{format_currency(amount)} bond (Schuldschein) from the bank"
                  else
                    "#{corporation.name} takes no bond (Schuldschein)"
                  end
          @log << "#{director.name} takes the Aktienrückkauf marker for #{corporation.name} " \
                  '(occupies 1 cert limit slot for the rest of the game)'
        end

        def execute_buyback_payout!(corporation)
          half_price = buyback_half_price(corporation)
          @log << "#{corporation.name} buys back half of every certificate at #{format_currency(half_price)} " \
                  "per 10%, paying #{format_currency(half_price * 10)} from its treasury"
          corporation.share_holders.each do |entity, percent|
            next if entity == corporation
            next if percent.zero?

            payment = (percent / 10) * half_price
            corporation.spend(payment, entity.player? ? entity : @bank)
            @log << "#{corporation.name} pays #{format_currency(payment)} to #{buyback_payee_name(entity)} " \
                    "(#{percent}% → #{percent / 2}%)"
          end
          halve_shares!(corporation)
        end

        def buyback_payee_name(entity)
          return entity.name if entity.player?
          return 'the Bank for market shares' if entity == @share_pool

          'the Bank for IPO shares'
        end

        def repay_bond!(corporation)
          owed = bond_amount(corporation)
          return unless owed.positive?
          return unless corporation.cash >= owed

          corporation.spend(owed, @bank)
          @corp_bonds[corporation.id] = 0
          @log << "#{corporation.name} repays #{format_currency(owed)} bond"
        end

        def num_certs(entity)
          super - paired_five_percent_certs(entity) + buyback_markers(entity).size
        end

        def paired_five_percent_certs(entity)
          five_percent_certs = entity.shares.count do |share|
            share.percent == 5 && share.counts_for_limit && share.corporation.counts_for_limit
          end
          (five_percent_certs.to_f / 2).floor
        end

        def buyback_markers(entity)
          (@buyback_done || {}).select { |_, director| director == entity }.keys
        end

        def status_array(corporation)
          status = []
          if buyback_done?(corporation)
            status << ['5% shares', 'bold']
            status << ['Treasury: one 50% certificate (Aktienrückkauf)', 'bold']
          end
          status << ["Bond (Schuldschein) #{format_currency(bond_amount(corporation))}", 'bold'] if bond?(corporation)
          status unless status.empty?
        end

        def player_card_rows(player)
          markers = buyback_markers(player)
          return if markers.empty?

          ['Aktienrückkauf', markers.join(', ')]
        end

        def monopoly_threshold
          60
        end

        def monopoly_fee(share)
          par = share.corporation.par_price&.price || 0
          (par * 0.2).ceil
        end

        def halve_shares!(corporation)
          return if corporation.shares_of(corporation).any? { |s| s.percent == 50 && !s.buyable }

          all_shares = @_shares.values.select { |s| s.corporation == corporation }
          corporation.share_holders.clear

          next_idx = all_shares.map(&:index).max + 1
          split_certs = []

          all_shares.each do |share|
            if share.percent == 30
              share.percent = 10
              extra = Share.new(corporation, owner: share.owner, percent: 5, index: next_idx)
              next_idx += 1
              split_certs << extra
            else
              share.percent /= 2
            end
            corporation.share_holders[share.owner] += share.percent
          end

          split_certs.each do |cert|
            cert.owner.shares_by_corporation[corporation] << cert
            corporation.share_holders[cert.owner] += cert.percent
            @_shares[cert.id] = cert
          end

          corporation.forced_share_percent = 5
          corporation.instance_variable_set(:@price_multiplier, 0.5)

          treasury_cert = Share.new(corporation, owner: corporation, percent: 50, index: next_idx)
          treasury_cert.buyable = false
          treasury_cert.counts_for_limit = false
          corporation.share_holders[corporation] += 50
          corporation.shares_by_corporation[corporation] << treasury_cert
          @_shares[treasury_cert.id] = treasury_cert

          update_cache(:shares)
          @log << "#{corporation.name} now holds one 50% certificate in its treasury (cannot be sold); " \
                  'all other certificates are halved and shares are 5% from now on'
        end

        def end_game!(reason = nil)
          apply_bond_penalties!
          super
        end

        def apply_bond_penalties!
          @corp_bonds.each do |corp_id, amount|
            next unless amount.positive?

            director = @buyback_done[corp_id]
            next unless director.respond_to?(:penalty)

            director.penalty = (director.penalty || 0) + amount
            corp = corporation_by_id(corp_id)
            @log << "#{director.name} owes #{format_currency(amount)} bond on #{corp.name} " \
                    '(deducted from final score)'
          end
        end

        def corp_bonus_revenue(corporation, routes)
          return 0 unless (bonuses = CORP_BONUSES[corporation.id])

          home = corporation.coordinates
          bonuses.each_with_index.sum do |bonus, i|
            case @bonus_state[[corporation.id, i]]
            when :unactivated
              would_activate?(bonus, routes, home) ? bonus[:route_bonus] : 0
            when :permanent
              bonus_on_route?(bonus, routes) ? bonus[:route_bonus] : 0
            else
              0
            end
          end
        end

        def activate_new_bonuses!(corporation, routes)
          return unless (bonuses = CORP_BONUSES[corporation.id])

          home = corporation.coordinates
          bonuses.each_with_index do |bonus, i|
            next unless @bonus_state[[corporation.id, i]] == :unactivated
            next unless would_activate?(bonus, routes, home)

            @bonus_state[[corporation.id, i]] = :permanent
            @log << "#{corporation.name} activates #{bonus[:name]} connection bonus " \
                    "(permanent +#{format_currency(bonus[:route_bonus])} per OR)"
          end
        end

        def routes_revenue(routes)
          return super if routes.empty?

          corp = routes.first.train.owner
          super + corp_bonus_revenue(corp, routes) + slc_route_bonus(corp, routes)
        end

        def check_golden_spike!(corporation, routes)
          return unless SLC_CORPS.include?(corporation.id)
          return if @slc_connected[corporation.id]
          return unless routes.any? { |r| r.visited_stops.any? { |s| s.hex.id == SLC_HEX } }

          @slc_connected[corporation.id] = true
          @log << "#{corporation.name} reaches Salt Lake City — transcontinental route active"

          return unless SLC_CORPS.all? { |sym| @slc_connected[sym] }
          return if @slc_bonus_paid

          @slc_bonus_paid = true
          golden_spike_event!
        end

        def float_corporation(corporation)
          super
          on_corporation_floated!(corporation)
        end

        def on_corporation_floated!(corporation)
          sym = CLOSE_ON_FLOATED[corporation.id]
          return unless sym

          close_private_if_open!(sym, "#{corporation.name} floats")
        end

        def on_first_payout!(corporation)
          sym = CLOSE_ON_FIRST_DIVIDEND[corporation.id]
          return unless sym

          close_private_if_open!(sym, "#{corporation.name} pays first dividend")
        end

        def close_private_if_open!(sym, reason)
          company = companies.find { |c| c.sym == sym && !c.closed? }
          return unless company

          company.close!
          @log << "#{company.name} closes (#{reason})"
        end

        def tile_lays(_entity)
          @phase.status.include?('two_tile_lays') ? self.class::TWO_TILE_LAYS : self.class::YELLOW_TILE_LAY
        end

        def place_home_token(corporation)
          super
          clear_graph_for_entity(corporation)
        end

        def corp_groups
          @corp_groups ||= CORP_GROUPS.transform_values { |syms| syms.map { |s| corporation_by_id(s) } }
        end

        def corp_group(corporation)
          corp_groups.find { |_, corps| corps.include?(corporation) }.first
        end

        def all_privates_sold?
          @companies.all? { |c| c.owner&.player? || c.closed? }
        end

        def group_available?(group_num)
          case group_num
          when 1 then all_privates_sold?
          when 2 then corp_groups[1].all? { |corp| corp.num_ipo_shares.zero? }
          when 3 then corp_groups[2].all?(&:floated?)
          else raise GameError, "Unknown corporation group #{group_num}"
          end
        end

        def can_par?(corporation, parrer)
          return false unless super

          group_available?(corp_group(corporation))
        end

        def sell_shares_and_change_price(bundle, allow_president_change: true, swap: nil, movement: nil)
          effective_percent = bundle.percent - (swap&.percent || 0)
          movement ||= effective_percent >= 10 ? :down_block : :none
          super(bundle, allow_president_change: allow_president_change, swap: swap, movement: movement)
        end

        def stock_round
          Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            Engine::Step::Exchange,
            Engine::Step::SpecialTrack,
            G1862UsaCanada::Step::BuySellParShares,
          ])
        end

        def operating_round(round_num)
          Round::Operating.new(self, [
            Engine::Step::Bankrupt,
            Engine::Step::Exchange,
            Engine::Step::SpecialTrack,
            Engine::Step::HomeToken,
            Engine::Step::Track,
            Engine::Step::Token,
            Engine::Step::Route,
            G1862UsaCanada::Step::Dividend,
            Engine::Step::DiscardTrain,
            Engine::Step::BuyTrain,
            G1862UsaCanada::Step::StockBuyback,
            G1862UsaCanada::Step::RepayBond,
          ], round_num: round_num)
        end

        private

        def slc_route_bonus(corporation, routes)
          return 0 unless SLC_CORPS.include?(corporation.id)
          return 0 unless routes.any? { |r| r.visited_stops.any? { |s| s.hex.id == SLC_HEX } }

          soc = company_by_id('SOC')
          soc && !soc.closed? ? SLC_ROUTE_BONUS_SOC : SLC_ROUTE_BONUS
        end

        def golden_spike_event!
          @log << '-- GOLDEN SPIKE! Transcontinental railroad complete --'
          SLC_CORPS.each do |sym|
            corp = corporation_by_id(sym)
            next unless corp&.floated?

            corp.share_holders.each do |entity, percent|
              next unless entity.player?

              bonus = (percent / 10) * GOLDEN_SPIKE_SHAREHOLDER_BONUS
              @bank.spend(bonus, entity)
              @log << "#{entity.name} receives #{format_currency(bonus)} Golden Spike bonus " \
                      "(#{percent}% #{corp.name})"
            end

            @stock_market.move_up(corp)
            @log << "#{corp.name} stock advances to #{format_currency(corp.share_price.price)}"
          end
        end

        def would_activate?(bonus, routes, home)
          bonus[:hexes].any? do |hex_id|
            routes.any? do |route|
              ids = route.visited_stops.map { |s| s.hex.id }
              ids.include?(hex_id) && ids.include?(home)
            end
          end
        end

        def bonus_on_route?(bonus, routes)
          bonus[:hexes].any? do |hex_id|
            routes.any? { |r| r.visited_stops.any? { |s| s.hex.id == hex_id } }
          end
        end
      end
    end
  end
end
