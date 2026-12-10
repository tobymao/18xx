# frozen_string_literal: true

require './spec/spec_helper'

describe Engine::Game::Base do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b]) }
  let(:per_stop_game) do
    Class.new(Engine::Game::G1889::Game) do
      def route_stop_revenues(_route, stops)
        stops.map(&:revenue)
      end
    end.new(%w[a b])
  end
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
      [%w[mine], %w[town city], %w[city offboard halt]],
    ]
  end

  def route_for(game, visits, distance, requires_token)
    game.define_singleton_method(:revenue_stops) { |_route| visits }
    train = instance_double(Engine::Train, distance: distance, requires_token: requires_token)
    instance_double(Engine::Route, train: train, corporation: nil, phase: game.phase)
  end

  def fits_rows?(stops, rows)
    used = Array.new(rows.size, 0)
    stops.all? do |stop|
      row = (0...rows.size).find { |index| rows[index]['nodes'].include?(stop.type) && used[index] < rows[index]['pay'] }
      used[row] += 1 if row
    end
  end

  def best_of_every_combination(visits, distance, requires_token)
    rows = distance.sort_by { |row| row['nodes'].size }
    candidates = visits.select { |stop| rows.any? { |row| row['pay'].positive? && row['nodes'].include?(stop.type) } }
    [rows.sum { |row| row['pay'] }, candidates.size].min.downto(1) do |size|
      best = nil
      best_revenue = 0
      candidates.combination(size) do |stops|
        next if requires_token && stops.none?(&:tokened)
        next unless fits_rows?(stops, rows)

        revenue = stops.sum(&:revenue)
        next unless revenue > best_revenue

        best = stops
        best_revenue = revenue
      end
      return best if best
    end
    []
  end

  it 'ignores per-stop revenues inherited past a revenue_for override' do
    subclass = Class.new(per_stop_game.class) do
      def revenue_for(route, stops)
        super + 50
      end
    end

    expect(per_stop_game.per_stop_route_revenue?).to be(true)
    expect(subclass.new(%w[a b]).per_stop_route_revenue?).to be(false)
  end

  it 'keeps stops that always fit in route order around the contested ones' do
    town_a = stop_class.new('town', 10, false)
    city_a = stop_class.new('city', 20, true)
    town_b = stop_class.new('town', 0, false)
    city_b = stop_class.new('city', 50, false)
    city_c = stop_class.new('city', 30, false)
    distance = [{ 'nodes' => %w[town], 'pay' => 2 }, { 'nodes' => %w[city offboard], 'pay' => 2 }]
    route = route_for(per_stop_game, [town_a, city_a, town_b, city_b, city_c], distance, true)

    expect(per_stop_game.compute_stops(route)).to eq([town_a, city_a, town_b, city_b])
  end

  it 'keeps a repeated stop where the search picked it' do
    mine = stop_class.new('mine', 10, false)
    city = stop_class.new('city', 30, false)
    town = stop_class.new('town', 20, true)
    distance = [
      { 'nodes' => %w[mine], 'pay' => 1 },
      { 'nodes' => %w[town city], 'pay' => 1 },
      { 'nodes' => %w[city offboard halt], 'pay' => 1 },
    ]
    route = route_for(per_stop_game, [mine, city, town, city], distance, true)

    expect(per_stop_game.compute_stops(route)).to eq([mine, town, city])
  end

  it 'picks the stops that checking every combination picks' do
    random = Random.new(1837)
    types = %w[city town offboard mine]
    routed = 0

    400.times do |example|
      nodes = layouts[random.rand(layouts.size)]
      distance = nodes.map { |row| { 'nodes' => row, 'pay' => random.rand(4) } }
      visits = Array.new(random.rand(1..9)) do
        stop_class.new(types[random.rand(types.size)], (random.rand(6) - 1) * 10, random.rand(3).zero?)
      end
      visits.insert(random.rand(visits.size), visits[random.rand(visits.size)]) if random.rand(5).zero?
      requires_token = random.rand(2).zero?
      expected = best_of_every_combination(visits, distance, requires_token)
      routed += 1 unless expected.empty?

      [game, per_stop_game].each do |subject|
        route = route_for(subject, visits, distance, requires_token)
        expect(subject.compute_stops(route)).to eq(expected), "example #{example}"
      end
    end
    expect(routed).to be > 200
  end
end
