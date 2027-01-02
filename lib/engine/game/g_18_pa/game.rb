# frozen_string_literal: true

require_relative 'entities'
require_relative 'map'
require_relative 'meta'
require_relative '../base'

module Engine
  module Game
    module G18PA
      class Game < Game::Base
        include_meta(G18PA::Meta)
        include Entities
        include Map

        TRACK_RESTRICTION = :semi_restrictive
        SELL_BUY_ORDER = :sell_buy
        TILE_RESERVATION_BLOCKS_OTHERS = :always
        CURRENCY_FORMAT_STR = '$%s'

        MUST_BUY_TRAIN = :always
        EBUY_DEPOT_TRAIN_MUST_BE_CHEAPEST = false
        SELL_AFTER = :operate
        SOLD_SHARES_DESTINATION = :corporation
        MARKET_SHARE_LIMIT = 80 # percent
        EBUY_FROM_OTHERS = :never

        BANK_CASH = 8_000

        CERT_LIMIT = {
          3 => { 7 => 17, 6 => 16, 5 => 15, 4 => 14, 3 => 13, 2 => 12, 1 => 11, 0 => 11 },
          4 => { 7 => 14, 6 => 13, 5 => 12, 4 => 11, 3 => 10, 2 => 9, 1 => 8, 0 => 8 },
          5 => { 7 => 12, 6 => 11, 5 => 10, 4 => 9, 3 => 8, 2 => 7, 1 => 6, 0 => 6 },
        }.freeze

        STARTING_CASH = { 3 => 500, 4 => 400, 5 => 350 }.freeze

        MARKET = [
          %w[90 100 110 125 140 160 180 200 225 250 275 300],
          %w[80 90 100 110p 125 140 160 180 200 225 250 275],
          %w[70 80 90p 100p 110 125 140 160 180 200],
          %w[60 70p 80p 90 100 110 125],
          %w[50 60 70 80 90],
        ].freeze

        STATION_BONUS = { '2' => 0, '3' => 10, '4' => 10, '5' => 20, '3D' => 30 }.freeze

        PHASES = [{ name: '2', train_limit: 2, tiles: [:yellow], operating_rounds: 2 },
                  {
                    name: '3',
                    on: '3',
                    train_limit: 2,
                    tiles: %i[yellow green],
                    operating_rounds: 2,
                  },
                  {
                    name: '4',
                    on: '4',
                    train_limit: 2,
                    tiles: %i[yellow green],
                    operating_rounds: 2,
                  },
                  {
                    name: '5',
                    on: '5',
                    train_limit: 2,
                    tiles: %i[yellow green brown],
                    operating_rounds: 2,
                  },
                  {
                    name: '3D',
                    on: '3D',
                    train_limit: 2,
                    tiles: %i[yellow green brown gray],
                    operating_rounds: 2,
                  }].freeze

        TRAINS = [
                  {
                    name: '2',
                    distance: [{ 'nodes' => %w[city offboard], 'pay' => 2, 'visit' => 2 },
                               { 'nodes' => ['town'], 'pay' => 99, 'visit' => 99 }],
                    price: 100,
                    rusts_on: '4',
                    num: 14,
                  },
                  {
                    name: '3',
                    distance: [{ 'nodes' => %w[city offboard], 'pay' => 3, 'visit' => 3 },
                               { 'nodes' => ['town'], 'pay' => 99, 'visit' => 99 }],
                    price: 200,
                    rusts_on: '3D',
                    num: 5,
                  },
                  {
                    name: '4',
                    distance: [{ 'nodes' => %w[city offboard], 'pay' => 4, 'visit' => 4 },
                               { 'nodes' => ['town'], 'pay' => 99, 'visit' => 99 }],
                    price: 400,
                    num: 3,
                    events: [{ 'type' => 'nyc_forms' }, { 'type' => 'may_convert_acquire' }],
                  },
                  {
                    name: '5',
                    distance: [{ 'nodes' => %w[city offboard], 'pay' => 5, 'visit' => 5 },
                               { 'nodes' => ['town'], 'pay' => 99, 'visit' => 99 }],
                    price: 500,
                    num: 99,
                    events: [{ 'type' => 'ferry_closes' }],
                  },
                  # The 2R trains are reserved for corps which buy in Minors 4-9
                  {
                    name: '2R',
                    distance: [{ 'nodes' => %w[city offboard], 'pay' => 2, 'visit' => 2 },
                               { 'nodes' => ['town'], 'pay' => 99, 'visit' => 99 }],
                    price: 0,
                    num: 6,
                    reserved: true,
                  },
                  {
                    name: '3D',
                    distance: [{ 'nodes' => %w[city offboard], 'pay' => 3, 'visit' => 3, 'multiplier' => 2 },
                               { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }],
                    price: 600,
                    num: 'unlimited',
                    available_on: '5',
                  },
        ].freeze

        SCRANTON_HEX = 'G12'
        SCRANTON_MARKER_ICON = 'mine'
        SCRANTON_MARKER_COST = 40
        DOUBLING_TOKEN_CORPS = %w[B&A ERIE PRR].freeze
        FERRY_BUILD_HEX = 'H23'
        FERRY_STOP_HEX = 'H25'
        FERRY_HEXES = [FERRY_BUILD_HEX, FERRY_STOP_HEX, 'G26'].freeze

        EVENTS_TEXT = Base::EVENTS_TEXT.merge(
          'ferry_closes' => ['Fall River ferry closes', 'The Fall River ferry can no longer be used'],
        ).freeze

        def new_auction_round
          Engine::Round::Auction.new(self, [
            G18PA::Step::PrivateAuction,
          ])
        end

        def stock_round
          Engine::Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            Engine::Step::Exchange,
            Engine::Step::SpecialTrack,
            G18PA::Step::BuySellParShares,
          ])
        end

        def operating_round(round_num)
          Round::Operating.new(self, [
            Engine::Step::Bankrupt,
            Engine::Step::SpecialToken,
            G18PA::Step::Track,
            G18PA::Step::BuyMiningToken,
            Engine::Step::Token,
            G18PA::Step::Route,
            G18PA::Step::Dividend,
            Engine::Step::DiscardTrain,
            Engine::Step::BuyTrain,
          ], round_num: round_num)
        end

        def setup
          @scranton_marker_ability = Engine::Ability::Description.new(
            type: 'description', description: 'Scranton +$40 (once per OR; no 3D)'
          )

          @minors.each do |minor|
            train = @depot.upcoming.first
            train.reserved = true
            train.buyable = false
            buy_train(minor, train, :free)
          end

          nyc_train = @depot.trains.reverse.find { |train| train.name == '3' }
          nyc_train.reserved = true
          nyc_train.buyable = false
          buy_train(corporation_by_id('NYC'), nyc_train, :free)

          # place the home station for all corporations and minors except NYC.
          (@minors + @corporations).each do |corporation|
            next if corporation.id == 'NYC'

            tile = hex_by_id(corporation.coordinates).tile
            tile.cities[corporation.city || 0].place_token(corporation, corporation.tokens.first, free: true)
          end
        end

        def minor_for(company)
          minor_by_id(company.id.delete_prefix('P'))
        end

        def after_buy_company(player, company, _price)
          minor = minor_for(company)
          minor.owner = player
          minor.float!
        end

        def buyable_bank_owned_companies
          @companies.reject { |company| company.closed? || company.owner }
        end

        def reorder_players(order = nil, **)
          super(@round.auction? ? :most_cash : order, **)
        end

        def cert_limit(_player = nil)
          self.class::CERT_LIMIT.fetch(@players.size).fetch(0)
        end

        def revenue_for(route, stops)
          bonus = self.class::STATION_BONUS.fetch(route.phase.name)
          return super if bonus.zero?

          stations = route.corporation.tokens.reject { |token| token.status == :flipped }.map(&:city)
          super + ((stations & stops).size * bonus)
        end

        def scranton_marker_available?
          hex_by_id(SCRANTON_HEX).tile.icons.any? { |icon| icon.name == SCRANTON_MARKER_ICON }
        end

        def scranton_marker?(entity)
          return false if !entity.corporation? || entity.type == :minor

          !scranton_markers(entity).empty?
        end

        def scranton_markers(entity)
          entity.all_abilities.select { |ability| ability.description == @scranton_marker_ability.description }
        end

        def connected_to_scranton?(entity)
          graph.reachable_hexes(entity).include?(hex_by_id(SCRANTON_HEX))
        end

        def can_buy_scranton_marker?(entity, check_graph = true)
          return false if !entity.corporation? || entity.type == :minor

          scranton_marker_available? &&
            !scranton_marker?(entity) &&
            entity.cash >= SCRANTON_MARKER_COST &&
            (!check_graph || connected_to_scranton?(entity))
        end

        def buy_scranton_marker(entity)
          raise GameError, 'Cannot buy a Scranton mining rights token' unless can_buy_scranton_marker?(entity, !loading)

          entity.spend(SCRANTON_MARKER_COST, @bank)
          entity.add_ability(@scranton_marker_ability.dup)
          @log << "#{entity.name} buys a Scranton bonus token for $#{SCRANTON_MARKER_COST}."

          tile_icons = hex_by_id(SCRANTON_HEX).tile.icons
          tile_icons.delete_at(tile_icons.index { |icon| icon.name == SCRANTON_MARKER_ICON })
        end

        def extra_revenue(entity, routes)
          return 0 unless scranton_marker?(entity)

          qualifies = routes.any? do |route|
            route.train.name != '3D' && route.visited_stops.any? { |stop| stop.hex.id == SCRANTON_HEX }
          end
          qualifies ? SCRANTON_MARKER_COST : 0
        end

        def submit_revenue_str(routes, show_subsidy)
          bonus = routes.empty? ? 0 : extra_revenue(routes.first.corporation, routes)
          return super if bonus.zero?

          revenue = routes_revenue(routes)
          "#{format_currency(revenue + bonus)} (#{format_currency(revenue)} routes + #{format_currency(bonus)} Scranton)"
        end

        def ferry_builder
          @ferry_builder ||= minor_by_id('5')
        end

        def ferry_build_hex?(hex)
          hex.id == FERRY_BUILD_HEX
        end

        def ferry_open?
          !@phase.available?('5') && hex_by_id(FERRY_BUILD_HEX).tile.name == '9'
        end

        def graph_skip_paths(_entity)
          return {} if ferry_open?

          FERRY_HEXES.flat_map { |id| hex_by_id(id).tile.paths }.to_h { |path| [path, true] }
        end

        def event_ferry_closes!
          hex = hex_by_id(FERRY_BUILD_HEX)
          if hex.tile != hex.original_tile
            @tiles << hex.tile unless hex.tile.unlimited
            hex.lay_downgrade(hex.original_tile)
          end
          @graph.clear_graph_for_all
          @log << '-- The Fall River ferry closes --'
        end

        def check_other(route)
          super
          stop_hexes = route.visited_stops.map { |stop| stop.hex.id }
          return unless stop_hexes.include?(FERRY_STOP_HEX)

          raise GameError, 'The Fall River ferry is closed' unless ferry_open?

          return if stop_hexes.include?('H21') && stop_hexes.include?('F27')

          raise GameError, 'A ferry route must include Islip and Providence'
        end
      end
    end
  end
end
