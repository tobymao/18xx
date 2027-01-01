# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G1862::Game do
  def synthetic_train(name)
    distance =
      if name.end_with?('F')
        name.to_i
      elsif name.end_with?('E')
        pay, visit = name.split('/').map(&:to_i)
        visit ||= pay
        [{ 'nodes' => %w[city offboard], 'pay' => pay, 'visit' => visit },
         { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 }]
      else
        pay, visit = name.split('/').map(&:to_i)
        visit ||= pay
        [{ 'nodes' => ['city'], 'pay' => pay, 'visit' => visit },
         { 'nodes' => ['town'], 'pay' => 99, 'visit' => 99 }]
      end
    Engine::Train.new(name: name, distance: distance, price: 0)
  end

  def connections_from_hexes(hexes)
    hexes.each_cons(2).map { |a, b| [b, a] }
  end

  def copy_connection(connection)
    if connection.is_a?(Hash)
      connection.transform_values { |value| value.is_a?(Array) ? value.dup : value }
    else
      connection.dup
    end
  end

  def build_routes(game, corporation, specs)
    game.define_singleton_method(:current_entity) { corporation }
    routes = []
    specs.each do |name, connections|
      train = synthetic_train(name)
      train.owner = corporation
      routes << Engine::Route.new(
        game,
        game.phase,
        train,
        connection_hexes: connections.map { |connection| copy_connection(connection) },
        routes: routes
      )
    end
    routes
  end

  def route_revenues(game, routes)
    routes.each do |route|
      route.routes = routes
      route.clear_cache!
    end
    game.instance_variable_set(:@cached_freight_sets, nil)
    game.instance_variable_set(:@global_stops, nil)
    game.routes_revenue(routes)
  end

  def normalized_freight_sets(game, routes)
    route_revenues(game, routes)
    game.freight_sets(routes).map { |set| set.map { |route| route.train.name }.sort }.sort
  end

  def real_route_revenues(game, routes)
    routes.each { |route| route.routes = [route] }
    Engine::AutoRouter.new(game).real_revenue(routes)
  end

  def recreate_reported_track(game)
    {
      'B13' => ['14-0', 0],
      'C12' => ['8851-1', 1],
      'E12' => ['794-0', 0],
      'F11' => ['791-1', 1],
      'G12' => ['57-6', 2],
    }.each do |hex_id, (tile_id, rotation)|
      tile = game.all_tiles.find { |candidate| candidate.id == tile_id }
      tile.rotate!(rotation)
      game.hex_by_id(hex_id).tile = tile
    end
    game.graph.clear
  end

  describe '1862_game_end_bank' do
    let(:corporation_id) { 'ECR' }

    context 'when a new corporation must upgrade its home hex to place its marker' do
      it 'offers the merge option before the home upgrade' do
        game = fixture_at_action(589)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.current_entity).to eq(corporation)
        expect(game.round.upgrade_before_token).to include(corporation)
        expect(game.round.active_step).to be_a(Engine::Game::G1862::Step::Merge)
        expect(game.round.actions_for(corporation)).to include('merge', 'pass')
        expect(game.round.actions_for(corporation)).not_to include('lay_tile')
      end

      it 'treats the marker as connected to the track on its home hex' do
        game = fixture_at_action(589)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.round.active_step.mergeable(corporation).map(&:id)).to eq(['E&H'])
      end

      it 'offers the home upgrade after the merge option is declined' do
        game = fixture_at_action(594)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.round.active_step).to be_a(Engine::Game::G1862::Step::HomeUpgrade)
        expect(game.round.actions_for(corporation)).to include('lay_tile')
        expect(game.round.actions_for(corporation)).not_to include('merge')
        expect(corporation.tokens.first.used).to be(false)
      end
    end

    context 'when permanent freight trains share an endpoint' do
      it 'runs them separately when that earns more revenue' do
        game = fixture_at_action(677, clear_cache: true)
        routes = []
        [
          ['H-2', [%w[G6 G8], %w[G4 G6], %w[F5 G4], %w[E6 F5], %w[D7 E6], %w[C8 D7]]],
          ['H-3', [%w[F9 G8], %w[G10 F9], %w[F11 G10]]],
        ].each do |train_id, connections|
          routes << Engine::Route.new(
            game,
            game.phase,
            game.train_by_id(train_id),
            connection_hexes: connections.map(&:dup),
            routes: routes
          )
        end

        expect(game.routes_revenue(routes)).to eq(250)
        expect(routes.map(&:revenue)).to eq([150, 100])
      end
    end

    context 'when a freight route ends at an offboard without cached chain hexes' do
      it 'finds the previous hex in the chain' do
        game = fixture_at_action(677, clear_cache: true)
        route = Engine::Route.new(
          game,
          game.phase,
          game.train_by_id('H-3'),
          connection_hexes: [
            %w[E2 F1],
            %w[D3 E2],
            %w[C4 D3],
            %w[B5 C4],
            %w[B7 B5],
            %w[B9 B7],
            %w[B11 B9],
            %w[B13 B11],
            %w[A14 B13],
          ]
        )
        route.routes = [route]
        offboard = route.visited_stops.find(&:offboard?)
        route.connection_data.each { |connection| connection[:chain].delete(:hexes) }

        expect(game.adjust_end([route], offboard).id).to eq('E2')
      end
    end

    context 'when recreating the reported overlapping freight runs' do
      it 'pays the reported $690' do
        game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
        recreate_reported_track(game)
        corporation = game.corporation_by_id('ECR')
        routes = build_routes(game, corporation, [
          ['7F', connections_from_hexes(%w[A14 B13 C12 D13 E12 F11 G12 H13])],
          ['6F', connections_from_hexes(%w[B13 C12 D13 E12 F11 G12 H13])],
        ])

        expect(route_revenues(game, routes)).to eq(690)
        expect(routes.map(&:revenue)).to eq([510, 180])
      end

      it 'combines the 5F with the 6F while running the 7F alone' do
        game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
        recreate_reported_track(game)
        corporation = game.corporation_by_id('ECR')
        routes = build_routes(game, corporation, [
          ['7F', connections_from_hexes(%w[A14 B13 C12 D13 E12 F11 G12 H13])],
          ['6F', connections_from_hexes(%w[B13 C12 D13 E12 F11 G12 H13])],
          ['5F', connections_from_hexes(%w[B13 C12 D13])],
        ])

        expect(route_revenues(game, routes)).to eq(630)
        expect(normalized_freight_sets(game, routes)).to eq([%w[5F 6F], %w[7F]])
      end
    end

    context 'when a 5E express shares stops with permanent freight trains' do
      it 'does not depend on whether the express is last or first' do
        specs = [
          ['9F', connections_from_hexes(%w[A8 B9 C8 D7 E6 F5])],
          ['6F', connections_from_hexes(%w[H9 H7 G8 G6 G4 F5])],
          ['5E', connections_from_hexes(%w[D9 C8 D7 E6 F5 G4 G6 G8 H7])],
        ]

        [specs, specs.reverse].each do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('E&H')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(710)
        end
      end
    end

    context 'when permanent freights use separate route lists in the autorouter' do
      it 'scores them without recursing' do
        specs = [
          ['9F', connections_from_hexes(%w[A8 B9 C8 D7 E6 F5])],
          ['6F', connections_from_hexes(%w[H9 H7 G8 G6 G4 F5])],
        ]

        totals = [specs, specs.reverse].map do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('E&H')
          routes = build_routes(game, corporation, ordered_specs)

          real_route_revenues(game, routes)
        end

        expect(totals).to eq([460, 460])
      end
    end

    context 'when EUR permanent freights meet only at London' do
      it 'keeps them combined at $190' do
        specs = [
          ['9F', [
            { 'from' => 'D15-0', 'hexes' => %w[D15 D13], 'to' => 'D13-0' },
            { 'from' => 'D13-0', 'hexes' => %w[D13 D11], 'to' => 'D11-0' },
            { 'from' => 'D11-0', 'hexes' => %w[D11 D9], 'to' => 'D9-0' },
            { 'from' => 'D9-0', 'hexes' => %w[D9 C8], 'to' => 'C8-0' },
            { 'from' => 'C8-0', 'hexes' => %w[C8 D7], 'to' => 'D7-0' },
            { 'from' => 'D7-0', 'hexes' => %w[D7 E6], 'to' => 'E6-0' },
            { 'from' => 'E6-0', 'hexes' => %w[E6 F5], 'to' => 'F5-0' },
            { 'from' => 'F5-0', 'hexes' => %w[F5 F3], 'to' => 'F3-0' },
            { 'from' => 'F3-0', 'hexes' => %w[F3 F1], 'to' => 'F1-2' },
          ]],
          ['7F', [
            { 'from' => 'D15-0', 'hexes' => %w[D15 E14], 'to' => 'E14-0' },
            { 'from' => 'E14-0', 'hexes' => %w[E14 E12], 'to' => 'E12-0' },
            { 'from' => 'E12-0', 'hexes' => %w[E12 F11], 'to' => 'F11-0' },
            { 'from' => 'F11-0', 'hexes' => %w[F11 F9 F7], 'to' => 'F7-0' },
          ]],
        ]

        [specs, specs.reverse].each do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('EUR')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(190)
          expect(game.freight_sets(routes).size).to eq(1)
        end
      end
    end

    context 'when freights share an off-board area but another run meets them at stations' do
      it 'runs all three separately in every train order' do
        specs = [
          ['6F', [
            { 'from' => 'F7-0', 'hexes' => %w[F7 F9 F11], 'to' => 'F11-0' },
            { 'from' => 'F11-0', 'hexes' => %w[F11 E12], 'to' => 'E12-0' },
            { 'from' => 'E12-0', 'hexes' => %w[E12 E14], 'to' => 'E14-0' },
            { 'from' => 'E14-0', 'hexes' => %w[E14 D15], 'to' => 'D15-0' },
          ]],
          ['7F', connections_from_hexes(%w[D15 D13 D11])],
          ['8F', [
            { 'from' => 'F7-0', 'hexes' => %w[F7 F9 F11], 'to' => 'F11-0' },
            { 'from' => 'F11-0', 'hexes' => %w[F11 E12], 'to' => 'E12-0' },
            { 'from' => 'E12-0', 'hexes' => %w[E12 D11], 'to' => 'D11-0' },
          ]],
        ]

        specs.permutation.each do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('ECR')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(410)
          expect(game.freight_sets(routes).map(&:size)).to eq([1, 1, 1])
        end
      end
    end

    context 'when non-permanent freights form a loop' do
      it 'scores the same total in every train order' do
        specs = [
          ['5F', connections_from_hexes(%w[D15 D13 D11])],
          ['4F', connections_from_hexes(%w[D11 D13 D15])],
        ]

        totals = specs.permutation.map do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('ECR')
          routes = build_routes(game, corporation, ordered_specs)

          expect(game.freight_sets(routes).size).to eq(1)
          route_revenues(game, routes)
        end

        expect(totals).to eq([200, 200])
      end
    end

    context 'when an express shares a stop with a freight loop' do
      it 'scores the loop at the best station without reusing an end point' do
        specs = [
          ['5F', connections_from_hexes(%w[D15 D13 D11])],
          ['4F', connections_from_hexes(%w[D11 D13 D15])],
          ['5E', connections_from_hexes(%w[D15 D13])],
        ]

        totals = specs.permutation.map do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('ECR')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(270)
          real_route_revenues(game, routes)
        end

        expect(totals).to eq([270] * 6)
      end
    end

    context 'when one freight has no route yet' do
      it 'scores the routed freight without recursing' do
        game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
        corporation = game.corporation_by_id('ECR')
        routes = build_routes(game, corporation, [
          ['6F', []],
          ['7F', connections_from_hexes(%w[D15 D13 D11])],
        ])
        routes.each do |route|
          route.routes = routes
          route.clear_cache!
        end

        expect(game.routes_revenue([routes.last])).to eq(260)
      end
    end

    context 'when three permanent freights meet only at an off-board area' do
      let(:specs) do
        [
          ['6F', connections_from_hexes(%w[D15 D13 D11])],
          ['7F', [
            { 'from' => 'D15-0', 'hexes' => %w[E14 D15], 'to' => 'E14-0' },
            { 'from' => 'E14-0', 'hexes' => %w[E12 E14], 'to' => 'E12-0' },
            { 'from' => 'E12-0', 'hexes' => %w[F11 E12], 'to' => 'F11-0' },
            { 'from' => 'F11-0', 'hexes' => %w[F7 F9 F11], 'to' => 'F7-0' },
          ]],
          ['8F', connections_from_hexes(%w[D15 D13 D11 D9])],
        ]
      end

      it 'chooses the same grouping and total in every train order' do
        totals = specs.permutation.map do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
          corporation = game.corporation_by_id('ECR')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(410)
          expect(game.freight_sets(routes).map { |set| set.map { |route| route.train.name }.sort }.sort)
            .to eq([%w[6F 7F], %w[8F]])
          real_route_revenues(game, routes)
        end

        expect(totals).to eq([410] * 6)
      end
    end

    context 'when the same route is entered again in the same array' do
      it 'does not reuse the cached freight sets' do
        game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
        corporation = game.corporation_by_id('ECR')
        game.define_singleton_method(:current_entity) { corporation }
        connections = [
          { 'from' => 'F7-0', 'hexes' => %w[F7 F9 F11], 'to' => 'F11-0' },
          { 'from' => 'F11-0', 'hexes' => %w[F11 E12], 'to' => 'E12-0' },
          { 'from' => 'E12-0', 'hexes' => %w[E12 D13], 'to' => 'D13-0' },
          { 'from' => 'D13-0', 'hexes' => %w[D13 D15], 'to' => 'D15-0' },
        ]
        routes = []
        add_route = lambda do
          train = synthetic_train('9F')
          train.owner = corporation
          route = Engine::Route.new(
            game,
            game.phase,
            train,
            connection_hexes: connections.map { |connection| copy_connection(connection) },
            routes: routes
          )
          routes << route
          route
        end

        first = add_route.call
        expect(game.routes_revenue([first])).to eq(310)

        routes.clear
        second = add_route.call
        expect(game.routes_revenue([second])).to eq(310)
      end
    end
  end

  describe '1862_game_end_stock_market' do
    context 'when an illegal freight set has only one end' do
      let(:specs) do
        [
          ['5F', connections_from_hexes(%w[D15 D13 D11])],
          ['6F', connections_from_hexes(%w[D11 D13 D15])],
          ['4F', [
            { 'from' => 'D15-0', 'hexes' => %w[E14 D15], 'to' => 'E14-0' },
            { 'from' => 'E14-0', 'hexes' => %w[E12 E14], 'to' => 'E12-0' },
          ]],
        ]
      end

      it 'returns -1 from the autorouter revenue' do
        game = Engine::Game.load('public/fixtures/1862/1862_game_end_stock_market.json')
        corporation = game.corporation_by_id('ECR')
        routes = build_routes(game, corporation, specs)

        expect(real_route_revenues(game, routes)).to eq(-1)
      end

      it 'does not cache a failed choice under the new routes' do
        game = Engine::Game.load('public/fixtures/1862/1862_game_end_stock_market.json')
        corporation = game.corporation_by_id('ECR')
        good = build_routes(game, corporation, specs.first(2))
        sets = game.freight_sets(good)
        bad = build_routes(game, corporation, specs)

        expect(real_route_revenues(game, bad)).to eq(-1)
        expect(game.freight_sets(good)).to equal(sets)
      end
    end

    context 'when the middle train of a freight chain is listed first' do
      it 'pays the same in every train order' do
        specs = [
          ['6F', [{ 'from' => 'H5-0', 'hexes' => %w[H5 I6], 'to' => 'I6-0' }]],
          ['7F', connections_from_hexes(%w[H5 G4 F5 F3])],
          ['8F', connections_from_hexes(%w[A8 B7 B9 C8 C6 D5 E4 F3])],
        ]

        totals = specs.permutation.map do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_stock_market.json')
          corporation = game.corporation_by_id('Y&N')
          routes = build_routes(game, corporation, ordered_specs)

          route_revenues(game, routes)
        end

        expect(totals).to eq([470] * 6)
      end
    end

    context 'when three permanent freights share a station' do
      let(:specs) do
        [
          ['9F', connections_from_hexes(%w[H5 G4 F5 E4 D5 C6 C4 B3 A2])],
          ['7F', connections_from_hexes(%w[H5 G4 F5 E4 D3 E2 F1])],
          ['6F', [{ 'from' => 'H5-0', 'hexes' => %w[H5 I6], 'to' => 'I6-0' }]],
        ]
      end

      it 'combines the 9F and 6F and runs the 7F alone for $710' do
        [specs, specs.reverse].each do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_stock_market.json')
          corporation = game.corporation_by_id('Y&N')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(710)
          expect(normalized_freight_sets(game, routes)).to eq([%w[6F 9F], %w[7F]])
        end
      end

      it 'pays $710 through the autorouter in every train order' do
        totals = specs.permutation.map do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_stock_market.json')
          corporation = game.corporation_by_id('Y&N')
          routes = build_routes(game, corporation, ordered_specs)

          real_route_revenues(game, routes)
        end

        expect(totals).to eq([710] * 6)
      end

      it 'keeps permanent freights combined when that earns more revenue' do
        specs = [
          ['9F', [
            { 'from' => 'H5-0', 'hexes' => %w[H5 G4], 'to' => 'G4-0' },
            { 'from' => 'G4-0', 'hexes' => %w[G4 F5], 'to' => 'F5-0' },
            { 'from' => 'F5-0', 'hexes' => %w[F5 F7], 'to' => 'F7-0' },
            { 'from' => 'F7-0', 'hexes' => %w[F7 F9], 'to' => 'F9-0' },
            { 'from' => 'F9-0', 'hexes' => %w[F9 F11], 'to' => 'F11-0' },
            { 'from' => 'F11-0', 'hexes' => %w[F11 E12], 'to' => 'E12-0' },
            { 'from' => 'E12-0', 'hexes' => %w[E12 E14], 'to' => 'E14-0' },
            { 'from' => 'E14-0', 'hexes' => %w[E14 D15], 'to' => 'D15-0' },
          ]],
          ['6F', [{ 'from' => 'H5-0', 'hexes' => %w[H5 I6], 'to' => 'I6-0' }]],
        ]

        [specs, specs.reverse].each do |ordered_specs|
          game = Engine::Game.load('public/fixtures/1862/1862_game_end_stock_market.json')
          corporation = game.corporation_by_id('Y&N')
          routes = build_routes(game, corporation, ordered_specs)

          expect(route_revenues(game, routes)).to eq(530)
          expect(game.freight_sets(routes).size).to eq(1)
        end
      end
    end

    context 'when manually routing two trains after the autorouter' do
      it 'labels the omitted stop without stale stops from the autorouter' do
        game = fixture_at_action(224, clear_cache: true)
        corporation = game.corporation_by_id('Y&N')
        trains = game.route_trains(corporation)
        Engine::AutoRouter.new(game).path(trains.sort_by(&:price), corporation)
        hexes = %w[F5 E6 D7 D9 E10 E12]
        routes = build_routes(game, corporation, [
          ['2/3L', connections_from_hexes(hexes)],
          ['2/3L', connections_from_hexes(hexes)],
        ])

        expect { routes.last.revenue }.to raise_error(Engine::GameError, 'At least one route must include home token')
        expect(routes.last.revenue_str).to eq('F5-E6-D7-[D9]-E10-E12')
      end
    end

    context 'when an express route only visits towns' do
      it 'shows the route without an omitted stop' do
        game = fixture_at_action(224)
        corporation = game.corporation_by_id('Y&N')
        connections = [{ 'from' => 'E6-0', 'hexes' => %w[D7 E6], 'to' => 'D7-0' }]
        route = build_routes(game, corporation, [['2/3E', connections]]).first

        expect(route.revenue_str).to eq('E6-D7')
      end
    end
  end

  describe 'unique stops' do
    it 'counts an off-board area once across its hexes' do
      game = Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json')
      london = %w[A12 A14 B15 C14 D15].flat_map do |hex_id|
        game.hex_by_id(hex_id).tile.nodes.select { |node| node.groups.include?('London') }
      end

      expect(game.unique_stops(london).size).to eq(1)
    end
  end

  describe '#place_home_token' do
    let(:players) { %w[a b c d e f g h] }
    let(:game) { described_class.new(players) }
    let(:starting_corporation) do
      game.corporations.find { |corporation| game.hex_by_id(corporation.coordinates).tile.exits.empty? }
    end
    let(:other_corporations) { game.corporations - [starting_corporation] }
    let(:earliest_corporation) { other_corporations[0] }
    let(:earlier_corporation) { other_corporations[1] }
    let(:latest_corporation) { other_corporations[2] }
    let(:merging_corporation) { other_corporations[3] }
    let(:home_hex) { game.hex_by_id(starting_corporation.coordinates) }
    let(:home_city) { home_hex.tile.cities.first }

    def place_station_token(corporation)
      token = corporation.next_token
      game.place_token!(home_city, corporation, token, check_tokenable: false)
      token
    end

    before do
      home_hex.lay(Engine::Tile.from_code('two_slot_city', :green, 'city=revenue:30,slots:2'))
    end

    it 'removes the most recently placed token, even when it fills an earlier slot' do
      earliest_token = place_station_token(earliest_corporation)
      earlier_token = place_station_token(earlier_corporation)
      earliest_token.destroy!
      latest_token = place_station_token(latest_corporation)

      expect(home_city.tokens).to eq([latest_token, earlier_token])

      game.place_home_token(starting_corporation)

      expect(latest_token.city).to be_nil
      expect(earlier_token.city).to eq(home_city)
      expect(home_city.tokened_by?(starting_corporation)).to be(true)
    end

    it 'treats a token swapped in a merger as placed when the token it replaced was' do
      earlier_token = place_station_token(earlier_corporation)
      latest_token = place_station_token(latest_corporation)
      game.swap_token(merging_corporation, earlier_corporation, earlier_token)
      swapped_token = home_city.tokens.first

      game.place_home_token(starting_corporation)

      expect(latest_token.city).to be_nil
      expect(swapped_token.city).to eq(home_city)
      expect(swapped_token.corporation).to eq(merging_corporation)
    end
  end
end
