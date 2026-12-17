# frozen_string_literal: true

require_relative 'meta'
require_relative '../base'
require_relative 'map'
require_relative 'entities'
require_relative 'share_pool'
require_relative '../../round/operating'
require_relative '../cities_plus_towns_route_distance_str'

module Engine
  module Game
    module G1835
      class Game < Game::Base
        attr_accessor :pr_can_form, :conversion_choice_during_or
        attr_reader :preussen_may_float

        include_meta(G1835::Meta)
        include CitiesPlusTownsRouteDistanceStr
        include G1835::Entities
        include G1835::Map

        CURRENCY_FORMAT_STR = '%sM'
        # game end current or, when the bank is empty
        GAME_END_CHECK = { bank: :current_or }.freeze
        # bankrupt is allowed, player leaves game
        BANKRUPTCY_ALLOWED = true

        PLAYER_VALUE_INCLUDES_COMPANIES = false

        BANK_CASH = 12_000
        PAR_PRICES = {
          'PR' => 154,
          'BY' => 92,
          'SX' => 88,
          'BA' => 84,
          'WT' => 84,
          'HE' => 84,
          'MS' => 80,
          'OL' => 80,
        }.freeze
        CERT_LIMIT = { 3 => 19, 4 => 15, 5 => 12, 6 => 11, 7 => 9 }.freeze

        STARTING_CASH = { 3 => 600, 4 => 475, 5 => 390, 6 => 340, 7 => 310 }.freeze
        # money per initial share sold
        CAPITALIZATION = :incremental

        MUST_SELL_IN_BLOCKS = false
        BUY_SHARE_FROM_OTHER_PLAYER = true

        TOKEN_PLACEMENT_ON_TILE_LAY_ENTITY = :owner

        EBUY_DEPOT_TRAIN_MUST_BE_CHEAPEST = false
        EBUY_FROM_OTHERS = :always

        MUST_BUY_TRAIN = :always

        # brown tiles - in addition to the default - cannot be built into unless there is track on the other side
        IMPASSABLE_HEX_COLORS = %i[blue brown gray red].freeze
        TRACK_RESTRICTION = :permissive

        MARKET = [['', '', '', ''] + %w[132 148 166 186 208 232 258 286 316 348 382 418],
                  ['', ''] + %w[98 108 120 134 150 168 188 210 234 260 288 318 350 384],
                  %w[82 86 92p 100 110 122 136 152 170 190 212 236 262 290 320],
                  %w[78 84p 88p 94 102 112 124 138 154p 172 192 214], %w[72 80p 86 90 96 104 114 126 140],
                  %w[64 74 82 88 92 98 106],
                  %w[54 66 76 84 90]].freeze

        PHASES = [
          {
            name: '1',
            on: '2',
            train_limit: { minor: 2, major: 4 },
            tiles: [:yellow],
            status: ['two_tile_lays'],
            operating_rounds: 1,
          },
          {
            name: '2.1',
            on: '3',
            train_limit: { minor: 2, major: 4 },
            tiles: %i[yellow green],
            status: %w[can_buy_trains lay_or_upgrade],
            operating_rounds: 2,
          },
          {
            name: '2.2',
            on: '4',
            train_limit: { minor: 1, major: 3, prussian: 4 },
            tiles: %i[yellow green],
            status: %w[can_buy_trains lay_or_upgrade],
            operating_rounds: 2,
          },
          {
            name: '3',
            on: '5',
            train_limit: { minor: 0, major: 2, prussian: 3 },
            tiles: %i[yellow green brown],
            status: %w[can_buy_trains lay_or_upgrade],
            operating_rounds: 3,
          },
        ].freeze

        def self.plus_train_distance(distance)
          [{ 'nodes' => ['town'], 'pay' => distance, 'visit' => distance },
           { 'nodes' => %w[city offboard town], 'pay' => distance, 'visit' => distance }]
        end

        TRAINS = [{ name: '2', distance: 2, price: 80, rusts_on: '4', num: 9 },
                  { name: '2+2', distance: plus_train_distance(2), price: 120, rusts_on: '4+4', num: 4 },
                  { name: '3', distance: 3, price: 180, rusts_on: '6', num: 4 },
                  { name: '3+3', distance: plus_train_distance(3), price: 270, rusts_on: '6+6', num: 3 },
                  { name: '4', distance: 4, price: 360, num: 3, events: [{ 'type' => 'pr_can_form' }] },
                  { name: '4+4', distance: plus_train_distance(4), price: 440, num: 1, events: [{ 'type' => 'pr_must_form' }] },
                  {
                    name: '5',
                    distance: 5,
                    price: 500,
                    num: 2,
                    events: [{ 'type' => 'forced_pr_exchange' }, { 'type' => 'close_companies' }],
                  },
                  { name: '5+5', distance: plus_train_distance(5), price: 600, num: 1 },
                  { name: '6', distance: 6, price: 600, num: 2 },
                  { name: '6+6', distance: plus_train_distance(6), price: 720, num: 4 }].freeze

        EVENTS_TEXT = Base::EVENTS_TEXT.merge(
          'pr_can_form' => ['Optional Preußen Formation', 'Preußen can choose to form now or at beginning of SR/OR'],
          'pr_must_form' => ['Preußen Formation', 'Preußen forms immediately'],
          'forced_pr_exchange' => ['Forced Preußen exchange',
                                   'Remaining Preußen privates and minors will be exchanged for Preußen shares']
        ).freeze

        STATUS_TEXT = Base::STATUS_TEXT.merge(
          'can_buy_trains' => ['Buy trains', 'Can buy trains from other corporations'],
          'two_tile_lays' => ['Two tile lays', 'Major corporations may lay 2 yellow tiles, minor corporations lay 1 yellow tile'],
          'lay_or_upgrade' => ['Lay or upgrade', 'Corporations may lay 1 tile or upgrade 1 tile']
        ).freeze

        LAYOUT = :pointy

        SELL_MOVEMENT = :down_block
        SELL_BUY_ORDER = :sell_buy_sell
        SELL_AFTER = :operate

        HOME_TOKEN_TIMING = :float
        STOCK_MARKET_TOKEN_TIMING = :float

        MARKET_TEXT = Base::MARKET_TEXT.merge(par: "Par values (#{PAR_PRICES
          .group_by { |_, price| price }
          .map { |price, corporations| "#{price} → #{corporations.map(&:first).join(', ')}" }
          .join('; ')})")

        CORPORATION_BLOCKS = [%w[BY SX], %w[BA WT HE PR], %w[MS OL]].freeze

        LAY_OR_UPGRADE = [{ lay: true, upgrade: true }].freeze
        TWO_LAYS = [{ lay: true, upgrade: false }, { lay: true, upgrade: false }].freeze

        ALSACE_HEXES = %w[N4 M5].freeze

        def setup
          prussian.shares.last(7).each { |s| s.buyable = false }
          prussian.shares.first.buyable = false

          @corporations.each do |corp|
            corp.shares.reject(&:president).each { |share| share.double_cert = (share.percent == 20) }
          end

          @draft_round_num = 1
          @preussen_may_float = false

          @corporations.select { |corp| major?(corp) }.each do |corp|
            corp.par_price = @stock_market.par_prices.find { |share_price| share_price.price == PAR_PRICES[corp.id] }
          end

          corporation_by_id('BY').ipoed = true
          corporation_by_id('SX').ipoed = true
          corporation_by_id('MS').forced_share_percent = 10
          corporation_by_id('OL').forced_share_percent = 10

          @corporation_blocks = CORPORATION_BLOCKS.map { |block| block.map { |c| corporation_by_id(c) } }

          # PR does not need a reservation, since its home token is put where 2's token was
          hex_by_id('E19').tile.remove_reservation!(prussian)

          @minors.each do |minor|
            hex_by_id(minor.coordinates).tile.cities[minor.city || 0].add_reservation!(minor)
          end
        end

        def option_clemens?
          @optional_rules&.include?(:clemens)
        end

        def company_header(company)
          return 'MINOR' if '123456'.include?(company.sym)
          return 'SHARE' if company.sym == 'BY_D'

          'PRIVATE COMPANY'
        end

        def init_share_pool
          G1835::SharePool.new(self)
        end

        def price_movement_chart
          [
            ['Action', 'Share Price Change'],
            ['Dividend 0 or withheld', '1 ←'],
            ['Dividend paid', '1 →'],
            ['Any number of shares sold', '1 ↓ per sell action'],
            ['Corporation sold out at end of SR', '1 ↑'],
          ]
        end

        def init_round
          round_num = @draft_round_num || 1
          G1835::Round::Draft.new(self, [
            G1835::Step::SwapChoice, # we don't actually swap during Draft, but need the round state to be set
            G1835::Step::Draft,
            ], round_num: round_num, reverse_order: round_num == 1 && option_clemens?)
        end

        def new_draft_round
          @log << "-- #{round_description('Draft')} --"
          init_round
        end

        def next_round!
          return super if all_drafted?

          clear_programmed_actions
          @round =
            case @round
            when G1835::Round::Draft
              reorder_players
              new_operating_round(@draft_round_num)
            when G1835::Round::Operating
              @draft_round_num += 1
              new_draft_round
            end
        end

        def operating_round(round_num)
          G1835::Round::Operating.new(self, [
            G1835::Step::SwapChoice,
            Engine::Step::Bankrupt,
            G1835::Step::DiscardTrain,
            G1835::Step::MinorExchange,
            Engine::Step::HomeToken,
            G1835::Step::SpecialTrack,
            Engine::Step::SpecialToken,
            G1835::Step::Track,
            G1835::Step::Token,
            Engine::Step::Route,
            G1835::Step::Dividend,
            G1835::Step::BuyTrain,
          ], round_num: round_num)
        end

        def stock_round
          G1835::Round::Stock.new(self, [
            Engine::Step::HomeToken,
            G1835::Step::MinorExchange,
            G1835::Step::SwapChoice,
            G1835::Step::BuySellParShares,
          ])
        end

        def all_drafted?
          companies.all? { |c| c.owner || c.closed? }
        end

        def bundles_for_corporation(share_holder, corporation, shares: nil)
          return [] unless share_holder.player?
          return [] unless corporation.ipoed

          shares ||= share_holder.shares_of(corporation)
          return [] if shares.empty?

          regular_shares, other_shares = shares
                                           .sort_by { |h| [h.president ? 1 : 0] }
                                           .partition { |share| share.percent == corporation.share_percent }

          bundles = []
          prefixes(regular_shares).product(prefixes(other_shares)).each do |regular_bundle, other_bundle|
            bundle_shares = regular_bundle + other_bundle
            next if bundle_shares.empty?

            bundles << Engine::ShareBundle.new(bundle_shares, bundle_shares.sum(&:percent))
          end

          # Put bundles with "other" shares further back in the array
          bundles.sort_by { |b| [b.percent, b.shares.map { |s| s.percent != corporation.share_percent ? 1 : 0 }] }
        end

        def prefixes(array)
          (0..array.size).map { |i| array.take(i) }
        end

        def shares_for_presidency_swap(shares, num_shares)
          shares_taken = []
          num_shares_taken = 0

          shares.each do |share|
            break if num_shares_taken >= num_shares

            shares_taken << share
            num_shares_taken += share.num_shares(ceil: false)
          end

          if num_shares_taken != num_shares
            raise GameError, "Could not find exactly #{num_shares} while searching for shares to swap. Found #{num_shares_taken}."
          end

          shares_taken
        end

        def maybe_ipo_next_block(corporation)
          block = @corporation_blocks.find { |corporation_block| corporation_block.include?(corporation) }
          all_in_block_sold = block.all? { |corp| corp.shares.select(&:buyable).empty? }
          return unless all_in_block_sold
          return if block == @corporation_blocks.last

          next_block = @corporation_blocks[@corporation_blocks.index(block) + 1]
          @log << 'All shares of the current block have been sold.'\
                  " The next block is now available, starting with #{next_block.first.name}"
          next_block.each { |corp_to_ipo| corp_to_ipo.ipoed = true }
        end

        def num_certs(entity)
          super + owned_minors(entity).size
        end

        def active_players
          return super unless @round.active_step.is_a?(G1835::Step::MinorExchange)

          [@round.active_step.current_entity.player].compact
        end

        def cert_limit(player = nil)
          return @cert_limit unless player

          @cert_limit + @corporations.count { |corporation| major?(corporation) && player.percent_of(corporation) >= 80 }
        end

        def check_sale_timing(entity, bundle)
          return super unless bundle.corporation == prussian

          prussian.floated?
        end

        def sold_out?(corporation)
          return super unless corporation == prussian

          prussian.player_share_holders.values.sum + prussian.reserved_shares.sum(&:percent) == 100
        end

        def corporation_available?(corp)
          return !corporation_by_id('BA').shares.first&.president if corp == prussian

          block = @corporation_blocks.find { |corporation_block| corporation_block.include?(corp) }
          index_in_block = block.index(corp)
          return true if index_in_block.zero?

          block[index_in_block - 1].floated?
        end

        def can_par?(_corporation, _parrer)
          false
        end

        def sorted_corporations
          ipoed, others = corporations.partition(&:ipoed)
          floated, not_floated = ipoed.partition(&:floated)
          floated.sort + not_floated + others
        end

        def revenue_for(route, stops)
          super + (hamburg_ferry?(route) ? -10 : 0)
        end

        def revenue_str(route)
          str = super
          str += " (#{format_currency(-10)} Hamburg ferry)" if hamburg_ferry?(route)
          str
        end

        def hamburg_hex
          @hamburg_hex ||= hex_by_id('C11')
        end

        def hamburg_ferry?(route)
          return false unless hamburg_hex.tile.color == :brown
          return false unless route.hexes.include?(hamburg_hex)

          north_edge_used = route.paths.any? { |path| path.tile.hex == hamburg_hex && [2, 3, 4].intersect?(path.exits) }
          south_edge_used = route.paths.any? { |path| path.tile.hex == hamburg_hex && [0, 1, 5].intersect?(path.exits) }
          north_edge_used && south_edge_used
        end

        def tile_lays(entity)
          return TWO_LAYS if major?(entity) && @phase.status.include?('two_tile_lays')

          LAY_OR_UPGRADE
        end

        def upgrades_to?(from, to, special = nil, selected_company: nil)
          # green double cities cannot be upgraded any further
          return false if %w[14 15].include?(from.name)
          return true if EXTRA_UPGRADES[from.name]&.include?(to.name)

          super
        end

        def after_tile_lay
          possibly_close_obb
        end

        def possibly_close_obb
          return if obb.closed?

          @obb_hexes ||= obb.abilities
                   .find { |ability| ability.type == :tile_lay }
                   .hexes.map { |hex_id| hex_by_id(hex_id) }
          return unless @obb_hexes
                           .map(&:tile)
                           .none? { |hex| hex.color == :white }

          @log << "#{obb.name} closes"
          obb.close!
        end

        def entity_can_use_company?(entity, _company)
          return false if entity.minor?

          super
        end

        # Modified to select operator if company is player owned
        def token_owner(entity)
          return @round.current_operator if entity&.company? && entity.owner&.player? && @round.operating?

          super
        end

        def ability_usable?(ability)
          # L6 cannot get tokened using the Pfalzbahnen as long as Baden has not placed its home token
          return false if pfalzbahnen_token_ability?(ability) && !pfalzbahnen_usable_to_token?
          if @round.respond_to?(:current_operator) && ability.type == :token
            return token_ability_usable?(ability, @round.current_operator)
          end

          super
        end

        def pfalzbahnen_token_ability?(ability)
          ability.type == :token && ability.owner == company_by_id('PB')
        end

        def pfalzbahnen_usable_to_token?
          corporation_by_id('BA').floated? && hex_by_id('L6').tile.color == :green
        end

        def token_ability_usable?(ability, corporation)
          ability.hexes&.any? do |hex_id|
            hex_by_id(hex_id)&.tile&.cities&.any? { |city| city.tokenable?(corporation, free: true) }
          end
        end

        def check_other(route)
          check_alsace(route)
        end

        def check_alsace(route)
          return if phase.name.to_i == 2
          return unless intersects_alsace_hexes?(route)

          raise GameError, 'Cannot visit Elsaß-Lothringen in yellow or brown phase'
        end

        def intersects_alsace_hexes?(route)
          @alsace_hexes ||= ALSACE_HEXES.map { |coord| hex_by_id(coord) }
          route.stops.map(&:hex).intersect?(@alsace_hexes)
        end

        def payout_companies
          return if @round.respond_to?(:payout_companies_done) && @round.payout_companies_done
          # omit paying out companies if any Prussian conversion could happen. Payout is then handled by MinorExchange
          # after all choices have been made
          return if before_first_possible_conversion_choice?

          super
          @round.payout_companies_done = true if @round.respond_to?(:payout_companies_done=)
        end

        def can_buy_train_from_others?
          @phase.status.include?('can_buy_trains')
        end

        def before_first_possible_conversion_choice?
          return false unless (@round.declined + @round.converted).empty?
          # Owner of 2 has the choice to form the PR
          return true if @pr_can_form && !prussian.floated?

          # PR has already been formed and not all minors/companies have been converted yet
          prussian.floated? && !prussian_exchangeables.reject(&:closed?).empty?
        end

        def major?(corporation)
          corporation.type == :major || corporation.type == :prussian
        end

        def obb
          @obb ||= company_by_id('OBB')
        end

        def prussian
          @pr ||= corporation_by_id('PR')
        end

        def berlin_potsdamer_bahn
          @berlin_potsdamer_bahn ||= minor_by_id('2')
        end

        def prussian_exchangeables
          @prussian_exchangeables ||= minors + prussian_companies
        end

        def prussian_companies
          @prussian_companies ||= %w[BB HB].map { |id| company_by_id(id) }
        end

        def event_pr_can_form!
          @log << "-- Event: #{EVENTS_TEXT['pr_can_form'][1]} --"
          @pr_can_form = true
          @conversion_choice_during_or = true
        end

        def event_pr_must_form!
          return if berlin_potsdamer_bahn.closed?

          @log << "-- Event: #{EVENTS_TEXT['pr_must_form'][1]} --"
          form_prussian!
        end

        def event_forced_pr_exchange!
          @log << "-- Event: #{EVENTS_TEXT['forced_pr_exchange'][1]} --"
          minors.reject(&:closed?).each do |minor|
            merge_minor!(minor)
          end
          prussian_companies.reject(&:closed?).each do |company|
            merge_company!(company)
          end
        end

        def form_prussian!
          @log << "#{prussian.id} forms"
          prussian.floatable = true
          prussian.floated = true
          float_corporation(prussian)

          @round.converted << berlin_potsdamer_bahn unless @round.converted.include?(berlin_potsdamer_bahn)
          merge_minor!(berlin_potsdamer_bahn)
        end

        def merge_company!(company, allow_president_change: true)
          exchange_prussian_share(allow_president_change, 10, company.owner)
          company.close!
        end

        def merge_minor!(minor, allow_president_change: true)
          @log << "#{minor.name} merges into #{prussian.name}"

          owner = minor.owner
          exchange_share_percentage = %w[2 4].include?(minor.id) ? 10 : 5

          exchange_prussian_share(allow_president_change, exchange_share_percentage, owner, president: minor.id == '2')

          if minor.cash.positive?
            @log << "#{prussian.name} receives #{format_currency(minor.cash)} from #{minor.name}'s treasury"
            minor.spend(minor.cash, prussian)
          end

          unless minor.trains.empty?
            trains_str = "#{minor.trains.map(&:name).join(', ')} train#{minor.trains.size > 1 ? 's' : ''}"
            @log << "#{prussian.name} receives #{trains_str}"
            minor.trains.dup.each { |t| buy_train(prussian, t, :free) }
          end

          # Preußen already has a token in Berlin and the rules forbid having more than one token per hex
          unless minor.id == '5'
            token = minor.tokens.first

            # make sure the first token (= home token) gets used during formation or other methods might behave
            # unexpectedly later, e.g. "maybe_place_home_token" called when buying shares
            if minor == berlin_potsdamer_bahn
              new_token = prussian.tokens.first
            else
              new_token = Token.new(prussian)
              prussian.tokens << new_token
            end

            token.swap!(new_token, check_tokenable: false)

            @log << "#{prussian.name} receives token (#{new_token.used ? new_token.city.hex.id : 'charter'})"
          end

          close_minor!(minor)

          graph.clear_graph_for(prussian)
        end

        def close_minor!(minor)
          minor.tokens.each(&:remove!)
          minor.close!
        end

        def exchange_prussian_share(allow_president_change, exchange_share_percentage, owner, president: false)
          @log << "#{owner.name} receives a #{exchange_share_percentage}% share of #{prussian.name}"
          exchange_share = if president
                             prussian.shares.first
                           else
                             prussian.reserved_shares.find do |share|
                               share.percent == exchange_share_percentage
                             end
                           end
          raise GameError, 'Preußen director not owned by Preußen anymore' if president && !exchange_share.president

          exchange_share.buyable = true
          @share_pool.transfer_shares(ShareBundle.new(exchange_share), owner, allow_president_change: allow_president_change)
        end

        def share_flags(shares)
          'h' * shares.map(&:percent).count(5)
        end

        def bundle_annotation(bundle)
          shares = bundle.shares
          annotation = ''
          annotation += share_flags(shares)
          annotation += ('d' * shares.count(&:double_cert))
          annotation += '*' if bundle.presidents_share
          return '' if annotation.empty?

          "[#{annotation}]"
        end

        def player_card_minors(player)
          owned_minors(player)
        end

        # Show minors in spreadsheet
        def all_corporations
          @minors + @corporations
        end

        def owned_minors(entity)
          @minors.select { |m| m.owner == entity }
        end
      end
    end
  end
end
