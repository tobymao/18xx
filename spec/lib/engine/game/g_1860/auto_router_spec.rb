# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

module Engine
  describe Game::G1860::Game do
    let(:game) { game_at_action('1860_game_end_bank', 489) }
    let(:corporation) { game.round.current_entity }
    let(:trains) { game.route_trains(corporation) }
    let(:routes_by_train) { AutoRouter.new(game).path(trains, corporation).first }
    let(:routes) { routes_by_train.values.flatten }

    def game_at_action(fixture, action)
      Engine::Game.load(File.join(FIXTURES_DIR, '1860', "#{fixture}.json"), at_action: action)
    end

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

    def bypassed(route)
      route.visited_stops[1..-2].select { |stop| game.custom_blocks?(stop, corporation) }
    end

    it 'offers routes that bypass one tokened-out city, and none that bypass two' do
      expect(corporation.id).to eq('C&N')
      expect(routes.map { |route| bypassed(route).size }.uniq).to contain_exactly(0, 1)
      expect(routes.any? { |route| bypassed(route).any? { |city| city.hex.id == 'J4' } }).to be(true)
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
      disjoint = pairs.select { |a, b| !a.paths.intersect?(b.paths) }
      two = disjoint.select { |pair| pair.all? { |route| game.tokened_out?(route) } }
      one = disjoint.select { |pair| pair.one? { |route| game.tokened_out?(route) } }

      expect(two).not_to be_empty
      expect(two.map { |pair| router.real_revenue(pair) }.uniq).to eq([-1])
      expect(one.map { |pair| router.real_revenue(pair) }.max).to eq(450)
    end

    it 'keeps tokened-out cities blocking in the graph used for track and tokens' do
      default_graph = Engine::Graph.new(game)

      expect(game.graph.connected_nodes(corporation)).to eq(default_graph.connected_nodes(corporation))
      expect(game.graph.connected_hexes(corporation)).to eq(default_graph.connected_hexes(corporation))
    end

    context 'without the option to re-enter hexes' do
      let(:game) { game_at_action('19354', 327) }

      it 'does not walk on after re-entering a hex' do
        walked = walk(token_city) do |_, visited_paths, _|
          visited_paths.keys.map { |path| path.hex.id }.chunk_while { |a, b| a == b }.map(&:first)
        end

        expect(walked).not_to be_empty
        expect(walked.all? { |hexes| hexes.uniq == hexes }).to be(true)
      end
    end
  end
end
