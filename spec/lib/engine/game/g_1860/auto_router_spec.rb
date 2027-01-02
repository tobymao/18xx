# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

module Engine
  describe Game::G1860::Game do
    let(:corporation) { game.round.current_entity }
    let(:trains) { game.route_trains(corporation) }
    let(:routes_by_train) { AutoRouter.new(game).path(trains, corporation).first }
    let(:routes) { routes_by_train.values.flatten }

    def token_city
      game.graph.connected_nodes(corporation).keys.find { |node| node.tokened_by?(corporation) }
    end

    def walk(node)
      results = []
      game.graph.walk_token(node, corporation: corporation, links: true) do |path, visited_paths, visited|
        results << yield(path, visited_paths, visited)
        nil
      end
      results
    end

    describe '1860_game_end_bank' do
      let(:game) { fixture_at_action(489) }

      it 'offers routes that bypass one tokened-out city, and none that bypass two' do
        expect(corporation.id).to eq('C&N')
        expect(routes.map { |route| game.bypassed_cities(route).size }.uniq).to contain_exactly(0, 1)
        expect(routes.any? { |route| game.bypassed_cities(route).any? { |city| city.hex.id == 'J4' } }).to be(true)
      end

      it 'does not walk from a halt, or stop at one' do
        halt = game.graph.connected_nodes(corporation).keys.find(&:halt?)
        ends = walk(token_city) { |path, _, visited| path.nodes.find { |node| !visited[node] } }.compact

        expect(walk(halt) { true }).to be_empty
        expect(ends).not_to be_empty
        expect(ends.any?(&:halt?)).to be(false)
      end

      it 'stops walking at a second tokened-out city' do
        bypasses = walk(token_city) do |_, _, visited|
          visited.keys.count { |node| node != token_city && game.custom_blocks?(node, corporation) }
        end

        expect(bypasses.max).to eq(1)
      end

      it 'lets only one train bypass a tokened-out city when routes are combined' do
        router = AutoRouter.new(game)
        pairs = routes_by_train.values.reduce(:product)
        disjoint = pairs.reject { |a, b| a.paths.intersect?(b.paths) }
        two = disjoint.select { |pair| pair.all? { |route| game.bypassed_cities(route).any? } }
        one = disjoint.select { |pair| pair.one? { |route| game.bypassed_cities(route).any? } }

        expect(two).not_to be_empty
        expect(two.map { |pair| router.real_revenue(pair) }.uniq).to eq([-1])
        expect(one.map { |pair| router.real_revenue(pair) }.max).to eq(450)
      end

      it 'refuses a route that bypasses two tokened-out cities' do
        route = Engine::Route.new(game, game.phase, trains.first, connection_hexes: [
          { 'from' => 'I3-0', 'hexes' => %w[I3 J4], 'to' => 'J4-0' },
          { 'from' => 'J4-0', 'hexes' => %w[J4 J6], 'to' => 'J6-0' },
          { 'from' => 'J6-0', 'hexes' => %w[J6 I5], 'to' => 'I5-0' },
          { 'from' => 'I5-0', 'hexes' => %w[I5 H6 G5], 'to' => 'G5-1' },
          { 'from' => 'G5-1', 'hexes' => %w[G5], 'to' => 'G5-0' },
        ])

        expect(game.bypassed_cities(route).map { |city| city.hex.id }).to eq(%w[J4 J6])
        expect { route.revenue(suppress_check_route_combination: true) }
          .to raise_error(GameError, 'Route can only bypass one tokened-out city')
      end

      it 'counts a bypassed city when the first connection lists its ends in reverse' do
        route = routes.find { |r| r.connection_data.size > 1 && game.bypassed_cities(r).include?(r.connection_data[1][:left]) }
        first, *rest = route.connection_data
        reversed = first.merge(left: first[:right], right: first[:left])
        reversed_route = Engine::Route.new(game, game.phase, route.train, connection_data: [reversed, *rest])

        expect(reversed_route.visited_stops.first).to eq(game.bypassed_cities(route).first)
        expect(game.bypassed_cities(reversed_route)).to eq(game.bypassed_cities(route))
      end

      it 'keeps tokened-out cities blocking in the graph used for track and tokens' do
        default_graph = Engine::Graph.new(game)

        expect(game.graph.connected_nodes(corporation)).to eq(default_graph.connected_nodes(corporation))
        expect(game.graph.connected_hexes(corporation)).to eq(default_graph.connected_hexes(corporation))
      end
    end
  end
end
