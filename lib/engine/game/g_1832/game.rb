# frozen_string_literal: true

require_relative '../g_1870/game'
require_relative 'entities'
require_relative 'map'
require_relative 'market'
require_relative 'meta'
require_relative 'phases'
require_relative 'share'
require_relative 'share_pool'
require_relative 'trains'
require_relative '../base'

module Engine
  module Game
    module G1832
      class Game < Game::Base
        include_meta(G1832::Meta)
        include G1832::Entities
        include G1832::Map
        include G1832::Market
        include G1832::Phases
        include G1832::Trains

        attr_accessor :sell_queue, :reissued, :coal_token_counter, :coal_company_sold_or_closed, :p4_invested_in,
                      :saved_or_round

        CORPORATION_CLASS = G1832::Corporation
        SHARE_CLASS = G1832::Share
        MULTIPLE_BUY_ONLY_FROM_MARKET = true
        MUST_SELL_IN_BLOCKS = true
        EBUY_FROM_OTHERS = :never
        ALWAYS_SHOW_PAR_PRICE = true

        CLOSED_CORP_TRAINS_REMOVED = false

        CURRENCY_FORMAT_STR = '$%s'
        BANK_CASH = 12_000
        CAPITALIZATION = :full
        FLOAT_PERCENT = 60
        HISTORICAL_ORDER = %w[ACL SALR CG GRR SOU A&WP N&W L&N GMO FECR].freeze
        HISTORICAL_ORDER_NAMES = %w[first second third fourth fifth sixth seventh eighth ninth tenth].freeze

        SOUTHERN_BANK_STARTING_CASH = {
          2 => 1200,
          3 => 800,
          4 => 600,
          5 => 480,
          6 => 400,
          7 => 343,
        }.freeze

        STANDARD_GAME_END_CHECK = { bankrupt: :immediate, bank: :full_or }.freeze
        FINISH_ON_400_GAME_END_CHECK = { bankrupt: :immediate, bank: :full_or, stock_market: :immediate }.freeze

        IPO_RESERVED_NAME = 'Treasury'
        SYSTEM_MAX_PAR = 275

        MIAMI_HEX_ID = 'N16'
        FECR_COMPANY_ID = 'FECR'

        REISSUE_MIN_PAR = 68
        REISSUE_MAX_PAR = 200

        TILE_LAYS = [{ lay: true, upgrade: true }, { lay: :not_if_upgraded, upgrade: false }].freeze
        SYSTEM_TILE_LAYS = [{ lay: true, upgrade: true },
                            { lay: :not_if_upgraded, upgrade: false },
                            { lay: true, upgrade: :not_if_upgraded, cannot_reuse_same_hex: true }].freeze

        CERT_LIMIT = {
          2 => { '10' => 28, '9' => 24, '8' => 21, '7' => 17, '6' => 14 },
          3 => { '10' => 20, '9' => 17, '8' => 15, '7' => 12, '6' => 10 },
          4 => { '10' => 16, '9' => 14, '8' => 12, '7' => 10, '6' => 8 },
          5 => { '10' => 13, '9' => 11, '8' => 9, '7' => 8, '6' => 6 },
          6 => { '10' => 11, '9' => 9, '8' => 8, '7' => 6, '6' => 5 },
          7 => { '10' => 9, '9' => 7, '8' => 6, '7' => 5, '6' => 4 },
        }.freeze

        STARTING_CASH = { 2 => 1050, 3 => 700, 4 => 525, 5 => 420, 6 => 350, 7 => 300 }.freeze

        def tile_lays(entity)
          return self.class::SYSTEM_TILE_LAYS if system?(entity)

          self.class::TILE_LAYS
        end

        def system?(entity)
          entity.corporation? && entity.type == :system
        end

        ASSIGNMENT_TOKENS = {
          'boomtown' => '/icons/1832/boomtown_token.svg',
          'P2' => '/icons/1832/cotton_token.svg',
          'P3' => '/icons/1832/port_token.svg',
        }.freeze

        EVENTS_TEXT = Base::EVENTS_TEXT.merge(
          'companies_buyable' => ['Companies become buyable', 'All companies may now be bought in by corporation'],
          'final_merger_chance' => ['Final Merger Chance', 'Last opportunity for mergers and takeovers'],
          'remove_tokens' => ['Remove Tokens', 'Remove private company tokens'],
          'remove_key_west_token' => ['Remove Key West Token', 'The Key West token is removed from Miami'],
          'miami_pays_printed_value' => ['Miami Pays Printed Value', 'Miami no longer scores $0 on its first run']
        ).freeze

        MARKET_TEXT = Base::MARKET_TEXT.merge(
          ignore_one_sale: 'Can only enter when 2 shares sold at the same time'
        ).freeze

        STATUS_TEXT = Base::STATUS_TEXT.merge(
          'can_buy_companies_from_other_players' => ['Interplayer Company Buy',
                                                     'Companies can be bought between players',
                                                     'The West Virginia Coalfields private company can be bought in for '\
                                                     'up to face value from the owning player'],
          'can_buy_companies' => ['Companies become buyable', 'All companies may now be bought in by corporations'],
        )

        def new_auction_round
          Engine::Round::Auction.new(self, [
            Engine::Step::CompanyPendingPar,
            Engine::Step::WaterfallAuction,
          ])
        end

        def stock_round
          refresh_miami_revenue_display
          G1870::Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            G1832::Step::Exchange,
            G1832::Step::BuySellParShares,
            G1832::Step::PriceProtection,
          ])
        end

        def operating_round(round_num)
          refresh_miami_revenue_display
          G1832::Round::Operating.new(self, [
            G1832::Step::Bankrupt,
            G1832::Step::Exchange,
            G1832::Step::BuyCompany,
            G1832::Step::Assign,
            G1870::Step::SpecialTrack,
            G1832::Step::Track,
            G1832::Step::Token,
            Engine::Step::Route,
            G1832::Step::Dividend,
            Engine::Step::DiscardTrain,
            G1870::Step::BuyTrain,
            [G1832::Step::BuyCompany, { blocks: true }],
            G1832::Step::PriceProtection,
          ], round_num: round_num)
        end

        def init_stock_market
          G1870::StockMarket.new(game_market, self.class::CERT_LIMIT_TYPES,
                                 multiple_buy_types: self.class::MULTIPLE_BUY_TYPES)
        end

        def init_share_pool
          G1832::SharePool.new(self, allow_president_sale: self.class::PRESIDENT_SALES_TO_MARKET)
        end

        def ipo_reserved_name(_entity = nil)
          'Treasury'
        end

        def setup
          @sell_queue = []
          @reissued = {}
          @coal_token_counter = 5
          @miami_pays_from_round = nil
          @p4_invested_in = nil
          @started_in_round = {}
          @final_merger_triggered = false
          @saved_or_round = nil

          coal_company.max_price = coal_company.value

          @sharp_city ||= @all_tiles.find { |t| t.name == '5' }
          @gentle_city ||= @all_tiles.find { |t| t.name == '6' }
          @straight_city ||= @all_tiles.find { |t| t.name == '57' }

          @tile_141 ||= @all_tiles.find { |t| t.name == '141' }
          @tile_142 ||= @all_tiles.find { |t| t.name == '142' }
          @tile_143 ||= @all_tiles.find { |t| t.name == '143' }
          @tile_144 ||= @all_tiles.find { |t| t.name == '144' }

          refresh_miami_revenue_display
        end

        def option_diesels?
          @optional_rules&.include?(:diesels)
        end

        def option_southern_bank?
          @optional_rules&.include?(:southern_bank)
        end

        def option_finish_on_400?
          @optional_rules&.include?(:finish_on_400)
        end

        def option_historical_order?
          @optional_rules&.include?(:historical_order)
        end

        def game_trains
          self.class::EARLY_TRAINS + (option_diesels? ? DIESEL_LATE_TRAINS : STANDARD_LATE_TRAINS)
        end

        def game_phases
          self.class::EARLY_PHASES + (option_diesels? ? DIESEL_LATE_PHASES : STANDARD_LATE_PHASES)
        end

        def game_companies
          return self.class::STANDARD_COMPANIES unless option_southern_bank?

          companies = self.class::STANDARD_COMPANIES.dup
          companies.insert(4, self.class::SOUTHERN_BANK_COMPANY)
          companies
        end

        def game_market
          if option_finish_on_400?
            [FINISH_ON_400_TOP_LINE] + REST_OF_MARKET
          else
            [STANDARD_TOP_LINE] + REST_OF_MARKET
          end
        end

        def game_end_check_values
          option_finish_on_400? ? FINISH_ON_400_GAME_END_CHECK : STANDARD_GAME_END_CHECK
        end

        # §11.6.7: Systems hold twice the normal train limit.
        def train_limit(entity)
          super * (system?(entity) ? 2 : 1)
        end

        def available_programmed_actions
          [Action::ProgramMergerPass, Action::ProgramBuyShares, Action::ProgramSharePass]
        end

        def merge_rounds
          [G1832::Round::Merger]
        end

        def corps_available_for_systems
          @corporations.select { |c| c.operated? && c.type != :system }
        end

        def event_companies_buyable!
          coal_company.max_price = 2 * coal_company.value
        end

        def event_close_companies!
          super

          @coal_company_sold_or_closed = true
        end

        def event_close_remaining_companies!
          @log << '-- Event: All remaining private companies close --'
          @companies.each(&:close!)
        end

        # can't run to or through the West Virginia Coalfied hex (B14) without a coal token
        def check_distance(route, visits, _train = nil)
          return super if visits.none? { |v| v.hex == coal_hex } || route.train.owner.coal_token

          raise GameError, 'Corporation must own coal token to enter West Virginia Coalfields'
        end

        def event_final_merger_chance!
          return if option_no_mergers?

          @log << '-- Event: Final merger and takeover opportunity --'
          @final_merger_triggered = true
        end

        def final_merger_triggered?
          @final_merger_triggered
        end

        def interrupt_operating_round!(round)
          @saved_or_round = round
          @final_merger_triggered = false
        end

        def event_remove_tokens!
          removals = Hash.new { |h, k| h[k] = {} }

          @corporations.each do |corp|
            corp.assignments.dup.each do |company, _|
              if ASSIGNMENT_TOKENS[company]
                removals[company][:corporation] = corp.name
                corp.remove_assignment!(company)
              end
            end
          end

          @hexes.each do |hex|
            hex.assignments.dup.each do |company, _|
              if ASSIGNMENT_TOKENS[company] && company_by_id(company)
                removals[company][:hex] = hex.name
                hex.remove_assignment!(company)
              end
            end
          end

          removals.each do |company, removal|
            hex = removal[:hex]
            corp = removal[:corporation]
            @log << "-- Event: #{corp}'s #{company_by_id(company).name} token removed from #{hex} --"
          end
        end

        def port_company
          @port_company ||= company_by_id('P3')
        end

        def cotton_company
          @cotton_company ||= company_by_id('P2')
        end

        def highlight_city_assignment?(city)
          hex = city.hex
          return false unless hex.assigned?('P2')

          hex.assignments['P2'] == hex.tile.cities.index(city)
        end

        def can_hold_above_corp_limit?(_entity)
          true
        end

        def can_par?(corporation, parrer)
          return false if corporation.type == :system

          super
        end

        def par_corporation(corporation, share_price)
          super

          @started_in_round[corporation] = initial_auction? ? @round_counter + 1 : @round_counter
        end

        def initial_auction?
          @round.is_a?(Engine::Round::Auction)
        end

        def started_this_round?(corporation)
          @started_in_round[corporation] == @round_counter
        end

        def london_can_invest_in?(corporation)
          !@p4_invested_in && corporation.ipoed && !corporation.operated? && started_this_round?(corporation)
        end

        def london_company
          @london_company ||= company_by_id('P4')
        end

        def coal_company
          @coal_company ||= company_by_id('P5')
        end

        def coal_hex
          @coal_hex ||= hex_by_id('B14')
        end

        def miami_hex
          @miami_hex ||= hex_by_id(MIAMI_HEX_ID)
        end

        def fecr_corp
          @fecr_corp ||= corporation_by_id(FECR_COMPANY_ID)
        end

        def cotton_bonus(route, stops)
          cotton = 'P2'

          return 0 unless route.corporation.assigned?(cotton)

          stops.each do |stop|
            next unless stop.hex.assigned?(cotton)

            city_index = stop.hex.assignments[cotton]
            next unless stop.hex.tile.cities.index(stop) == city_index

            return 10
          end

          0
        end

        def atlantic_shipping_bonus(route, stops)
          revenue = route.corporation.assigned?('P3') ? 20 : 10

          found = stops.any? do |stop|
            stop.hex.assigned?('P3')
          end

          found ? revenue : 0
        end

        # Miami first-run rule: before phase 5, Miami is worth $0 to every corporation until the end of the
        # operating round in which it is first reached, even if phase 5 starts during that round. The round from
        # which it pays its printed value is set by that first run, or by the first 5-train if Miami was not reached.
        def miami_pays_printed_value?
          !@miami_pays_from_round.nil? && @round_counter >= @miami_pays_from_round
        end

        def miami_scores_zero?
          !miami_pays_printed_value?
        end

        def miami_zero_rule_settled?
          !@miami_pays_from_round.nil?
        end

        def record_miami_run!
          return if miami_zero_rule_settled?

          @miami_pays_from_round = @round_counter + 1
          @log << '-- Miami is included in a route for the first time and scores $0 for the rest of this operating round; ' \
                  'from the next operating round it pays its printed value --'
        end

        def refresh_miami_revenue_display
          tile = miami_hex.tile
          printed = tile.offboards.first.revenue_to_render
          if miami_scores_zero?
            scoring = phase.tiles.reverse.find { |color| printed.key?(color) }
            tile.revenue_to_render = [printed.to_h { |color, revenue| [color, color == scoring ? 0 : revenue] }]
          else
            tile.revenue_changed
          end
        end

        def event_miami_pays_printed_value!
          unless miami_zero_rule_settled?
            @miami_pays_from_round = @round_counter
            @log << '-- Event: Miami is no longer worth $0 on its first run and pays its printed value --'
          end

          refresh_miami_revenue_display
        end

        def miami_revenue(route, stops)
          revenue = 0

          miami_stop = stops.find { |stop| stop.hex == miami_hex }
          revenue -= miami_stop.route_revenue(route.phase, route.train) if miami_stop && miami_scores_zero?

          # Key West bonus: FECR earns +$50 when running to Miami with token placed (phases 3-7)
          revenue += 50 if miami_hex.assigned?(route.corporation) && miami_stop

          revenue
        end

        def revenue_for(route, stops)
          super +
            cotton_bonus(route, stops) +
            atlantic_shipping_bonus(route, stops) +
            miami_revenue(route, stops)
        end

        def key_west_holder
          @corporations.find { |corporation| miami_hex.assigned?(corporation) }
        end

        def miami_token_placed?
          !key_west_holder.nil?
        end

        def place_miami_token(corporation)
          miami_hex.tile.icons.reject! { |icon| icon.name == 'FECR_key_west' }
          miami_hex.assign!(corporation)
        end

        def event_remove_key_west_token!
          holder = key_west_holder
          return unless holder

          miami_hex.remove_assignment!(holder)
          @log << "-- Event: #{holder.name} loses Key West token --"
        end

        def can_gain_from_player?(entity, _bundle)
          entity.corporation?
        end

        def keeps_presidency_after_sale?(president, bundle)
          return false if bundle.presidents_share

          corporation = bundle.corporation
          holders = corporation.player_share_holders
          others = holders.reject { |holder, _| holder == president }.values.max || 0

          holders.fetch(president, 0) - bundle.percent >= others || others < corporation.presidents_percent
        end

        def sell_shares_and_change_price(bundle, allow_president_change: true, swap: nil, movement: nil)
          corporation = bundle.corporation
          president = corporation.owner
          seller = bundle.owner
          original_price = corporation.share_price
          original_place = original_price.corporations.index(corporation)

          super(bundle, allow_president_change: allow_president_change, swap: swap, movement: :none)
          drop_share_price_for_sale(bundle)
          @sell_queue << [bundle, president, seller, original_price, original_place]
        end

        def drop_share_price_for_sale(bundle)
          corporation = bundle.corporation
          old_price = corporation.share_price
          hit_soft_ledge = @stock_market.move_down_for_sale(corporation, bundle.num_shares)

          @log << "#{corporation.name} hits the ledge" if hit_soft_ledge
          log_share_price(corporation, old_price)
          share_price_changed(corporation, old_price)
          recalculate_round_order
        end

        def end_game!(game_end_reason)
          return unless @sell_queue.empty?

          super
        end

        def close_corporation(corporation, quiet: false)
          return if @sell_queue.any? { |bundle, _| bundle.corporation == corporation }

          super
        end

        def restore_share_price(corporation, original_price, original_place)
          old_price = corporation.share_price
          @stock_market.move(corporation, original_price.coordinates, force: true)
          original_price.corporations.insert(original_place, original_price.corporations.delete(corporation))
          log_share_price(corporation, old_price)
          share_price_changed(corporation, old_price)
          recalculate_round_order
        end

        def recalculate_round_order
          @round.recalculate_order if @round.respond_to?(:recalculate_order)
        end

        # A vice-president certificate is bought and sold as one certificate, not as two 5% shares. Offer it
        # as a bundle of its own, and together with 5% shares, rather than letting it fall in by size.
        def all_bundles_for_corporation(share_holder, corporation, shares: nil)
          return super if !system?(corporation) || corporation.vice_president_certs.empty?

          shares ||= share_holder.shares_of(corporation)
          vp_certs = shares.select(&:vice_president_cert?)
          bundles = if vp_certs.empty?
                      super
                    else
                      regular = shares - vp_certs
                      bundles = regular.empty? ? [] : super(share_holder, corporation, shares: regular)
                      without_president = bundles.reject { |bundle| bundle.shares.any?(&:president) }
                      (1..vp_certs.size).flat_map { |n| vp_certs.combination(n).to_a }.each do |group|
                        bundles << Engine::ShareBundle.new(group)
                        without_president.each { |bundle| bundles << Engine::ShareBundle.new(group + bundle.shares) }
                      end
                      bundles = bundles.select { |bundle| hands_over_presidency?(share_holder, bundle) }
                      bundles.sort_by { |bundle| [bundle.percent, bundle.shares.size] }
                    end
          bundles.select { |bundle| returns_change_after_swap?(share_holder, bundle) }
        end

        def returns_change_after_swap?(holder, bundle)
          return true if !bundle.presidents_share || !bundle.partial?

          corporation = bundle.corporation
          presidents_percent = bundle.presidents_share.percent
          returned = bundle.shares.sum(&:percent) - bundle.percent
          seller_keeps = holder.percent_of(corporation) - bundle.shares.sum(&:percent)
          market = share_pool.shares_of(corporation).reject(&:president) + bundle.shares.reject(&:president)

          successors(holder, bundle).all? do |successor|
            incoming = successor.shares_of(corporation).reject(&:president)
            moved = certificates_totalling(corporation, incoming, presidents_percent)
            next false unless moved

            market_after_swap = seller_keeps >= presidents_percent ? market : market + moved
            !certificates_totalling(corporation, market_after_swap, returned).nil?
          end
        end

        def successors(holder, bundle)
          corporation = bundle.corporation
          others = corporation.player_share_holders.reject { |other, _| other == holder }
          top = others.values.max || 0
          return [] if top < corporation.presidents_percent || top <= holder.percent_of(corporation) - bundle.percent

          others.select { |_, percent| percent == top }.keys
        end

        def shares_for_presidency_swap(shares, num_shares)
          corporation = shares.first&.corporation
          return super if !corporation || !system?(corporation) || corporation.vice_president_certs.empty?

          certificates_totalling!(corporation, shares.reject(&:president), num_shares * corporation.share_percent)
        end

        def certificates_totalling!(corporation, shares, percent)
          certificates_totalling(corporation, shares, percent) ||
            raise(GameError, "#{corporation.name} has no certificates totalling #{percent}% to move")
        end

        def certificates_totalling(corporation, shares, percent)
          vp_certs, regular = shares.partition(&:vice_president_cert?)
          share_percent = corporation.share_percent

          (0..vp_certs.size).each do |count|
            vp_taken = vp_certs.take(count)
            remainder = percent - vp_taken.sum(&:percent)
            next if remainder.negative? || (remainder % share_percent).positive?

            regular_count = (remainder.to_f / share_percent).floor
            return vp_taken + regular.take(regular_count) if regular_count <= regular.size
          end

          nil
        end

        def hands_over_presidency?(holder, bundle)
          return true unless bundle.presidents_share

          corporation = bundle.corporation
          others = corporation.player_share_holders.reject { |other, _| other == holder }.values.max || 0
          others > holder.percent_of(corporation) - bundle.percent
        end

        def num_certs(entity, price_protecting: false)
          bundle, _, _, original_price = @sell_queue.first if price_protecting
          protected_corporation = bundle&.corporation

          entity.shares.sum do |s|
            next 0 unless s.counts_for_limit

            corporation = s.corporation
            counts = corporation == protected_corporation ? original_price.counts_for_limit : corporation.counts_for_limit
            next 0 unless counts

            s.cert_size
          end + entity.companies.size
        end

        def can_protect_if_sold?
          true
        end

        def consenter_for_choice(entity, choice, label)
          merging = round.merging if round.respond_to?(:merging)
          return super unless merging

          president = merging[:target].owner
          president if president != entity.owner
        end

        def log_cost_discount(spender, _abilities, discount)
          return unless discount.positive?

          @log << "#{spender.name} lays track on its home hex, so the #{format_currency(discount)} terrain cost is waived"
        end

        def legal_tile_rotation?(_entity, _hex, _tile)
          true
        end

        def purchasable_companies(entity = nil)
          entity ||= current_entity
          return super unless @phase.name == '2'

          coal_company.owner&.player? ? [coal_company] : []
        end

        def after_sell_company(buyer, company, _price, _seller)
          return unless company == coal_company

          buyer.coal_token = true
          @coal_token_counter -= 1
          @coal_company_sold_or_closed = true
          log << "#{buyer.name} receives Coal token. #{@coal_token_counter} Coal tokens left in the game."
          log << '-- Corporations can now buy Coal tokens --'
        end

        def status_array(corporation)
          return unless corporation.coal_token

          ['Coal Token']
        end

        def all_potential_upgrades(tile, tile_manifest: false, selected_company: nil)
          upgrades = super

          return upgrades unless tile_manifest

          upgrades |= [@sharp_city] if tile.name == '3'
          upgrades |= [@straight_city] if tile.name == '4'
          upgrades |= [@gentle_city] if tile.name == '58'

          upgrades
        end

        def medium_city?(hex)
          hex.tile.color == :white && hex.tile.towns.any?(&:boom)
        end

        def upgrades_to_correct_color?(from, to, selected_company: nil)
          return true if medium_city_upgrade?(from, to)

          super
        end

        def upgrades_to_correct_city_town?(from, to)
          return true if medium_city_upgrade?(from, to)

          super
        end

        def medium_city_upgrade?(from, to)
          from.color == :yellow && to.color == :yellow && from.hex&.assigned?('boomtown') &&
            from.towns.one? && from.cities.empty? && to.towns.empty? && to.cities.one?
        end

        def reissue_prices
          @reissue_prices ||= stock_market.market[0].select do |share_price|
            share_price.price >= self.class::REISSUE_MIN_PAR && share_price.price <= self.class::REISSUE_MAX_PAR
          end
        end

        def reissued?(corporation)
          @reissued[corporation]
        end

        def graph_skip_paths(entity)
          return nil if entity.coal_token

          @skip_paths ||= {}

          return @skip_paths unless @skip_paths.empty?

          coal_hex.tile.paths.each do |path|
            @skip_paths[path] = true
          end

          @skip_paths
        end

        def mergers_allowed?
          !option_no_mergers? && @phase.status.include?('mergers_allowed')
        end

        def option_no_mergers?
          @optional_rules&.include?(:no_mergers)
        end

        def sorted_corporations
          return super unless option_historical_order?

          floated, unfloated = corporations.partition(&:floated?)
          in_order, others = unfloated.partition { |corporation| self.class::HISTORICAL_ORDER.include?(corporation.id) }

          floated.sort + in_order.sort_by { |corporation| self.class::HISTORICAL_ORDER.index(corporation.id) } + others
        end

        def status_str(corporation)
          return unless option_historical_order?
          return if corporation.floated?

          position = self.class::HISTORICAL_ORDER.index(corporation.id)
          return unless position

          "Floats #{self.class::HISTORICAL_ORDER_NAMES[position]}"
        end

        def unfloated_predecessors(corporation)
          position = self.class::HISTORICAL_ORDER.index(corporation.id)
          self.class::HISTORICAL_ORDER.first(position).map { |id| corporation_by_id(id) }.reject(&:floated?)
        end

        def historical_order_blocks?(bundle)
          return false unless option_historical_order?

          corporation = bundle.corporation
          position = self.class::HISTORICAL_ORDER.index(corporation.id)
          return false if !position || corporation.floated? || bundle.owner != corporation.ipo_owner
          return false if bundle.percent < corporation.percent_to_float

          !unfloated_predecessors(corporation).empty?
        end

        def next_round!
          @round =
            case @round
            when Engine::Round::Stock
              @operating_rounds = @phase.operating_rounds
              reorder_players
              mergers_allowed? ? new_merger_round : new_operating_round
            when G1832::Round::Merger
              @saved_or_round || new_operating_round
            when Engine::Round::Operating
              # the first 6-train interrupted this OR for a merger round
              @saved_or_round ? new_merger_round : super
            else
              super
            end
        end

        def new_merger_round
          @log << "-- #{round_description('Merger and Takeover')} --"
          G1832::Round::Merger.new(self, [
            G1832::Step::Merge,
            G1832::Step::SellSharesForTakeover,
            G1832::Step::PriceProtection,
            Engine::Step::DiscardTrain,
          ])
        end

        def merge_corporations
          @corporations.select { |c| !system?(c) && c.floated? }
        end

        # ── Merger helpers ────────────────────────────────────────────

        def available_systems
          @corporations.select { |c| system?(c) && !c.floated? }
        end

        def can_form_system?(corp1, corp2)
          return false if available_systems.empty?

          system_formation_qualifier?(corp1, corp2)
        end

        def system_formation_qualifier?(corp1, corp2)
          @players.any? do |p|
            p.shares_of(corp1).sum(&:percent) + p.shares_of(corp2).sum(&:percent) >= 40
          end
        end

        def corps_connected?(corp_a, corp_b)
          hexes_b = network_hexes(corp_b)
          return false if hexes_b.empty?

          hexes_a = network_hexes(corp_a)
          return false if hexes_a.empty?

          hexes_b_lookup = hexes_b.each_with_object({}) { |h, acc| acc[h] = true }

          visited = {}
          queue = hexes_a
          until queue.empty?
            hex = queue.shift
            next if visited[hex]

            visited[hex] = true
            return true if hexes_b_lookup.key?(hex)

            hex.neighbors.each do |edge, neighbor|
              next if visited[neighbor]
              next unless hex_is_connected(hex, edge, neighbor)

              queue << neighbor
            end
          end
          false
        end

        def hex_is_connected(hex, edge, neighbor)
          hex.tile.paths.any? { |p| p.exits.include?(edge) } &&
            neighbor.tile.paths.any? { |p| p.exits.include?(hex.invert(edge)) }
        end

        def takeover_cost(target)
          target_par = target.par_price&.price || target.share_price.price
          target_mkt = target.share_price.price

          cost = 0
          target.shares.select { |s| s.owner == target }.each do |s|
            cost += (s.percent.to_f / 10 * target_par).round
          end

          @share_pool.shares_of(target).each do |s|
            cost += (s.percent.to_f / 10 * target_mkt).round
          end

          @players.each do |player|
            player.shares_of(target).each do |s|
              cost += (s.percent.to_f / 10 * target_mkt).round
            end
          end

          cost
        end

        def can_afford_takeover?(buyer, target)
          buyer.cash + buyer.owner.cash + takeover_sale_proceeds(buyer, target) >= takeover_cost(target)
        end

        def takeover_sale_proceeds(buyer, target)
          @corporations.sum do |corporation|
            bundles = takeover_sellable_bundles(buyer, target, corporation)
            bundles.empty? ? 0 : bundles.max_by(&:percent).price
          end
        end

        def takeover_sellable_bundles(buyer, target, corporation)
          bundles_for_corporation(buyer.owner, corporation).select { |bundle| takeover_sellable?(buyer, target, bundle) }
        end

        def takeover_sellable?(buyer, target, bundle)
          president = buyer.owner

          bundle.owner == president &&
            bundle.corporation != target &&
            @share_pool.fit_in_bank?(bundle) &&
            can_dump?(president, bundle) &&
            (bundle.corporation != buyer || keeps_presidency_after_sale?(president, bundle))
        end

        # ── System formation (§11.6) ──────────────────────────────────

        def perform_system_formation(corp1, corp2, system)
          unless system_formation_qualifier?(corp1, corp2)
            raise GameError, "No player holds 40% of #{corp1.name} and #{corp2.name} combined"
          end

          @log << "#{corp1.name} and #{corp2.name} form #{system.name}"

          # 1. Set par & share price (average of two, rounded to nearest per §11.6.3)
          new_sp = merger_determine_merged_share_price(corp1, corp2)
          raise GameError, 'Cannot determine system share price' unless new_sp

          par_corporation(system, new_sp)
          system.par_price = system.original_par_price = merger_determine_merged_par_price(new_sp)
          system.ipoed = true

          # corp1 is the initiator. Capture its president before the presidencies are converted;
          # the initiating player breaks ties for the system presidency.
          initiating_player = corp1.owner

          # 2. Convert both component president certs into 10% VP certs of the system.
          # Each stays with whoever held the component presidency.
          merger_convert_presidencies_to_vp_certs(corp1, corp2, system)

          # 3. Exchange all remaining outstanding component shares 1:1 for system 5% shares
          merger_convert_regular_shares(corp1, corp2, system)

          # 4. President = player holding the largest system share percentage
          president = merger_find_president(system, initiating_player)

          # 5. Form the 20% president cert: president surrenders VP certs first, then regular
          # shares, until 20% is covered. Surrendered shares go to the bank.
          merger_form_president_cert(system, president)

          # 6. Transfer cash, trains, companies to system
          transfer_all_assets(corp1, system)
          transfer_all_assets(corp2, system)

          # 7. Replace map tokens (remove duplicates, assign remainder to system)
          system.tokens.clear
          transfer_tokens(corp1, system)
          transfer_tokens(corp2, system)

          # 8. Close component companies (force_next_entity! suppressed in merger round)
          system.system_shells = [corp1.id, corp2.id]
          [corp1, corp2].each { |corp| close_corporation(corp) }

          system.floated = true
          clear_graph_for_entity(system)
          @log << "#{system.name} formed at #{format_currency(new_sp.price)}"
        end

        # ── Takeover (§11.7) ─────────────────────────────────────────

        def perform_takeover(buyer, target)
          @log << "#{buyer.name} takes over #{target.name}"

          target_mkt = target.share_price.price
          total_cost = takeover_cost(target)

          player_payments = Hash.new(0)
          @players.each do |player|
            player.shares_of(target).each do |s|
              player_payments[player] += (s.percent.to_f / 10 * target_mkt).round
            end
          end

          if buyer.cash < total_cost
            needed    = total_cost - buyer.cash
            president = buyer.owner
            if president.cash < needed
              raise GameError, "#{president.name} cannot fund the takeover (needs #{format_currency(needed)})"
            end

            president.spend(needed, buyer)
            @log << "#{president.name} contributes #{format_currency(needed)} to fund takeover"
          end

          player_payments.each do |player, amount|
            buyer.spend(amount, player) if amount.positive?
          end

          bank_cost = total_cost - player_payments.values.sum
          buyer.spend(bank_cost, @bank) if bank_cost.positive?

          @log << "#{buyer.name} pays #{format_currency(total_cost)} to acquire #{target.name}"

          transfer_all_assets(target, buyer)

          transfer_tokens(target, buyer)

          close_corporation(target)

          # §11.7: cert limit moves one column right per shell removed.
          # close_corporation already applied one step; systems (2 shells) need a second.
          tighten_cert_limit_by_one if system?(target)
          clear_graph_for_entity(buyer)
        end

        private

        def merger_determine_merged_share_price(corp1, corp2)
          avg = (corp1.share_price.price + corp2.share_price.price) / 2.0
          cells = stock_market.market.flatten.compact
          nearest = cells.map(&:price).uniq.min_by { |p| [(p - avg).abs, -p] }
          leftmost = [corp1, corp2].min_by { |corp| corp.share_price.coordinates.last }
          row = leftmost.share_price.coordinates.first
          start = cells.select { |sp| sp.price == nearest }.min_by do |sp|
            [(sp.coordinates.first - row).abs, sp.coordinates.first]
          end
          merger_slide_down_diagonal(start)
        end

        def merger_slide_down_diagonal(share_price)
          loop do
            row, column = share_price.coordinates
            below = stock_market.market.dig(row + 1, column + 1)
            break if !below || below.price != share_price.price
            break if share_price.type != :ignore_one_sale && below.type == :ignore_one_sale

            share_price = below
          end
          share_price
        end

        def merger_determine_merged_par_price(share_price)
          return share_price if share_price.price <= self.class::SYSTEM_MAX_PAR

          stock_market.market.flatten.compact.find { |sp| sp.price == self.class::SYSTEM_MAX_PAR }
        end

        def merger_convert_presidencies_to_vp_certs(corp1, corp2, system)
          [corp1, corp2].each do |corp|
            holder = corp.share_holders.keys.find { |h| h.player? && h.shares_of(corp).any?(&:president) }
            next unless holder

            holder.shares_of(corp).find(&:president).convert_to_vice_president_cert!(system)
            @log << "#{holder.name} receives VP certificate (10%) in #{system.name}"
          end
        end

        def merger_convert_regular_shares(corp1, corp2, system)
          system_reg = system.shares.reject(&:president).select { |s| s.owner == system }
          @log << "There are #{system_reg.count} system shares available"
          sys_idx = 0
          [corp1, corp2].each do |corp|
            corp.share_holders.dup.each do |holder, _|
              next if holder == corp

              holder.shares_of(corp).dup.each do |share|
                next if share.vice_president_cert?
                next unless sys_idx < system_reg.size

                share.transfer(@bank)
                @log << "#{holder.name} receives a regular #{system_reg[sys_idx].percent}% share in exchange for a component one"
                system_reg[sys_idx].transfer(holder)
                sys_idx += 1
              end
            end
          end
        end

        # The player with the highest percentage wins outright; ties go to the first tied
        # player clockwise from the initiating player (inclusive).
        def merger_find_president(system, initiating_player)
          order = @players.rotate(@players.index(initiating_player))
          top = order.map { |p| p.percent_of(system) }.max
          system.owner = order.find { |p| p.percent_of(system) == top }
          @log << "#{system.owner.name} is the system owner with #{system.owner.percent_of(system)}%"

          system.owner
        end

        def merger_form_president_cert(system, president)
          system_pres = system.shares.find(&:president)
          pct_needed = system_pres.percent
          to_surrender = []

          system.vice_president_certs.select { |v| v.owner == president }.each do |vp|
            break unless pct_needed.positive?

            to_surrender << vp
            pct_needed -= vp.percent
            @log << "#{vp.owner.name} is surrendering a VP cert and needs to surrender an additional #{pct_needed}%"
          end

          if pct_needed.positive?
            president.shares_of(system).reject(&:president).sort_by(&:percent).each do |share|
              break unless pct_needed.positive?

              to_surrender << share
              pct_needed -= share.percent
              @log << "#{share.owner.name} surrenders a #{share.percent}% cert; #{pct_needed}% still needed"
            end
          end

          to_surrender.each do |s|
            system.vice_president_certs.delete(s)
            s.transfer(@bank)
          end
          system_pres.transfer(president)

          @log << "#{president.name} becomes president of #{system.name}"
        end

        def transfer_all_assets(from_corp, to_corp)
          from_corp.spend(from_corp.cash, to_corp) if from_corp.cash.positive?
          transfer(:trains, from_corp, to_corp)
          transfer(:companies, from_corp, to_corp)
          transfer_coal_token(from_corp, to_corp)
          transfer_assignments(from_corp, to_corp)
          transfer_key_west_token(from_corp, to_corp)
        end

        def transfer_key_west_token(from_corp, to_corp)
          miami_hex.assign!(to_corp) if miami_hex.remove_assignment!(from_corp)

          ability = from_corp.all_abilities.find { |a| a.type == :assign_hexes && a.hexes == [MIAMI_HEX_ID] }
          return unless ability

          from_corp.remove_ability(ability)
          to_corp.add_ability(ability)
        end

        # Cotton and port tokens are tracked by assignment on the owning corporation as well as on the
        # hex; carry the corporation side over so the new owner keeps the revenue bonus.
        def transfer_assignments(from_corp, to_corp)
          from_corp.assignments.keys.each do |key|
            next unless ASSIGNMENT_TOKENS[key]

            to_corp.assign!(key, from_corp.assignments[key])
            from_corp.remove_assignment!(key)
          end
        end

        def transfer_coal_token(from_corp, to_corp)
          coal_count = [from_corp.coal_token, to_corp.coal_token].count(&:itself)
          return if coal_count.zero?

          if coal_count == 2
            @coal_token_counter += 1
            from_corp.coal_token = false
            @log << "#{to_corp.name} has duplicate Coal tokens; one returned. #{@coal_token_counter} Coal tokens remaining."
          end

          to_corp.coal_token = true
        end

        # to_corp inherits every token of from_corp, on the map or in supply, in addition to its own.
        # Tokens on the map replace from_corp's, using to_corp's supply; a token in a city where to_corp
        # already has one comes off the map and stays in to_corp's supply.
        def transfer_tokens(from_corp, to_corp)
          from_corp.tokens.size.times { to_corp.tokens << Engine::Token.new(to_corp, price: 100) }

          to_corp_cities = to_corp.tokens.select(&:city).each_with_object({}) { |t, h| h[t.city] = true }
          from_corp.tokens.select(&:city).each do |token|
            city = token.city
            if to_corp_cities.key?(city)
              token.remove!
              @log << "Duplicate token in #{city.hex.id} returned to #{to_corp.name}'s supply"
            else
              to_corp_cities[city] = true
              token.swap!(to_corp.next_token, check_tokenable: false)
            end
          end
        end

        def tighten_cert_limit_by_one
          player_count = @players.size
          limit_table = self.class::CERT_LIMIT[player_count]
          return unless limit_table.is_a?(Hash)

          virtual_size = @corporations.size - 1
          tighter = limit_table.reject { |k, _| k.to_i < virtual_size }.min_by(&:first)&.last
          @cert_limit = tighter if tighter
        end

        # Falls back to the home hex(es) while no tokens are on the map.
        def network_hexes(corp)
          placed = corp.placed_tokens.map(&:hex).compact.uniq
          return placed unless placed.empty?

          Array(corp.coordinates).map { |coord| hex_by_id(coord) }.compact
        end
      end
    end
  end
end
