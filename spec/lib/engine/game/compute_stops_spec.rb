# frozen_string_literal: true

require './spec/spec_helper'

describe Engine::Game::Base do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b]) }
  let(:stop_class) do
    Struct.new(:type, :revenue, :tokened) do
      def route_revenue(_phase, _train)
        revenue
      end

      def tokened_by?(_corporation)
        tokened
      end
    end
  end
  let(:layouts) do
    [
      [%w[town], %w[city offboard]],
      [%w[town], %w[city town offboard]],
      [%w[town], %w[offboard], %w[city town offboard]],
    ]
  end

  def route_for(visits, distance, requires_token)
    game.define_singleton_method(:revenue_stops) { |_route| visits }
    train = instance_double(Engine::Train, distance: distance, requires_token: requires_token)
    instance_double(Engine::Route, train: train, corporation: nil, phase: game.phase)
  end

  def stops_with_per_stop_revenues(route)
    game.define_singleton_method(:route_stop_revenues) { |_route, stops| stops.map(&:revenue) }
    game.compute_stops(route)
  ensure
    game.singleton_class.remove_method(:route_stop_revenues)
  end

  it 'keeps stops that always fit in route order around the contested ones' do
    town_a = stop_class.new('town', 10, false)
    city_a = stop_class.new('city', 20, true)
    town_b = stop_class.new('town', 0, false)
    city_b = stop_class.new('city', 50, false)
    city_c = stop_class.new('city', 30, false)
    distance = [{ 'nodes' => %w[town], 'pay' => 2 }, { 'nodes' => %w[city offboard], 'pay' => 2 }]
    route = route_for([town_a, city_a, town_b, city_b, city_c], distance, true)

    expect(stops_with_per_stop_revenues(route)).to eq([town_a, city_a, town_b, city_b])
  end

  it 'picks the same stops with per-stop revenues as with revenue_for' do
    random = Random.new(1837)
    types = %w[city town offboard]
    routed = 0

    400.times do |example|
      nodes = layouts[random.rand(layouts.size)]
      distance = nodes.map { |row| { 'nodes' => row, 'pay' => random.rand(4) } }
      visits = Array.new(random.rand(1..9)) do
        stop_class.new(types[random.rand(types.size)], (random.rand(6) - 1) * 10, random.rand(3).zero?)
      end
      visits.insert(random.rand(visits.size), visits[random.rand(visits.size)]) if random.rand(5).zero?
      route = route_for(visits, distance, random.rand(2).zero?)

      stops = game.compute_stops(route)
      routed += 1 unless stops.empty?

      expect(stops_with_per_stop_revenues(route)).to eq(stops), "example #{example}"
    end
    expect(routed).to be > 200
  end
end
