# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G18Mag::Game do
  let(:game) { described_class.new(%w[a b c], optional_rules: [:supporters]) }
  let(:city) { double(type: 'city', visit_cost: 1) }
  let(:town) { double(type: 'town', visit_cost: 1) }

  let(:plus_one_distance) do
    [
      { 'nodes' => %w[town], 'pay' => 1, 'visit' => 1 },
      { 'nodes' => %w[city offboard town], 'pay' => 3, 'visit' => 3 },
    ]
  end

  def route_with(distance, stops)
    train = instance_double(Engine::Train, distance: distance)
    instance_double(Engine::Route, train: train, visited_stops: stops)
  end

  describe 'a 3+1 train from Magyar Államvastutak while G&C is bought' do
    let(:plus_one_route) { route_with(plus_one_distance, [city, city, city, town]) }
    let(:six_train_route) { route_with(6, ([city] * 6) + ([town] * 3)) }

    before do
      game.instance_variable_set(:@round, double(rail_cars: ['G&C']))
      allow(plus_one_route).to receive(:routes).and_return([plus_one_route, six_train_route])
      allow(six_train_route).to receive(:routes).and_return([plus_one_route, six_train_route])
    end

    it 'does not count its 3 cities and 1 town as using G&C' do
      expect(game.gc_train?(plus_one_route)).to be(false)
    end

    it 'counts the 6-train route that exceeds its distance as using G&C' do
      expect(game.gc_train?(six_train_route)).to be(true)
      expect(game.other_gc_train?(six_train_route)).to be(false)
    end

    it 'accepts the 3+1 route' do
      expect { game.check_distance(plus_one_route, plus_one_route.visited_stops) }.not_to raise_error
    end

    it 'accepts the 6+6 route' do
      expect { game.check_distance(six_train_route, six_train_route.visited_stops) }.not_to raise_error
    end

    it 'counts G&C as used by the 6-train route' do
      expect(game.all_railcars_used?([plus_one_route, six_train_route])).to be(true)
    end

    it 'does not count G&C as used when only the 3+1 route runs its extra town' do
      within_distance_route = route_with(6, [city] * 6)

      expect(game.all_railcars_used?([plus_one_route, within_distance_route])).to be(false)
    end
  end

  describe 'hs_puhjabag_1762198060' do
    context 'when a minor with two 2-trains has bought G&C' do
      let(:game) { fixture_at_action(441) }
      let(:minor) { game.minor_by_id('2') }
      let(:trains) { game.route_trains(minor) }
      let(:router) { Engine::AutoRouter.new(game) }
      let(:train_routes) { router.path(trains, minor).first }

      def route_visiting(train, hex_ids)
        train_routes[train].find { |route| route.visited_stops.map { |stop| stop.hex.id }.sort == hex_ids.sort }
      end

      it 'has the auto-router reject running both trains as plus trains' do
        routes = [route_visiting(trains[0], %w[D19 C20 B23]), route_visiting(trains[1], %w[G14 G16 F17])]

        expect(routes.map(&:revenue)).to eq([90, 80])
        expect(router.real_revenue(routes)).to eq(-1)
      end

      it 'has the auto-router accept running either train as the plus train' do
        plus_first = [route_visiting(trains[0], %w[D19 C20 B23]), route_visiting(trains[1], %w[G14 G16])]
        plus_second = [route_visiting(trains[0], %w[G14 G16]), route_visiting(trains[1], %w[D19 C20 B23])]

        expect(router.real_revenue(plus_first)).to eq(160)
        expect(router.real_revenue(plus_second)).to eq(160)
      end
    end
  end
end
