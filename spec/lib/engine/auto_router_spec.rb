# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::AutoRouter do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:corporation) { game.corporations.first }

  it 'under MRI, where JS::Error is undefined, lets an error that is not a StandardError escape #compute' do
    allow(game).to receive(:route_trains).and_raise(NotImplementedError, 'missing title hook')

    expect { described_class.new(game).compute(corporation) }.to raise_error(NotImplementedError, 'missing title hook')
  end

  it 'starts at the tokened city on Fort Worth & Dallas before continuing to Cisco' do
    texas = Engine::Game::G18Texas::Game.new(%w[a b c])
    railroad = texas.corporation_by_id('T&P')

    # Use the printed cities at D9 and E4, with ordinary track tiles between them.
    [['D7', '9', 1], ['D5', '8', 4], ['E4', '5', 2]].each do |hex_id, tile_name, rotation|
      tile = texas.tiles.find { |t| t.name == tile_name }
      texas.hex_by_id(hex_id).lay(tile.rotate!(rotation))
    end

    middle, start = texas.hex_by_id('D9').tile.cities
    finish = texas.hex_by_id('E4').tile.cities.first
    start.place_token(railroad, railroad.tokens.first, free: true)
    train = texas.trains.find { |t| t.name == '3' }
    texas.buy_train(railroad, train, :free)

    routes, = described_class.new(texas).path([train], railroad)
    route = routes.fetch(train).find { |candidate| candidate.visited_stops.include?(finish) }

    expect(route).not_to be_nil
    expect(route.connection_hexes).to eq([
      { 'from' => start.signature, 'hexes' => ['D9'], 'to' => middle.signature },
      { 'from' => middle.signature, 'hexes' => %w[D9 D7 D5 E4], 'to' => finish.signature },
    ])
    expect(route.visited_stops).to eq([start, middle, finish])
  end

  describe '#path' do
    it 'finds a legal loop after walking the same track in an order that reuses a city' do
      fixture = JSON.parse(File.read('public/fixtures/18OEFrancePrussiaScenario/france_prussia_3p.json'))
      game = Engine::Game.load(fixture, at_action: 708)
      corporation = game.round.current_entity
      train_routes, = described_class.new(game).path(game.route_trains(corporation), corporation, path_timeout: 600)

      train_routes.each_value do |routes|
        expect(routes.map { |route| route.hexes.map(&:id) }).to include(%w[W32 X33 X35 W32])
      end
    end

    it 'builds routes without a token only for the trains that may run them' do
      game = Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374)
      corporation = game.round.active_step.current_entity
      trains = game.route_trains(corporation)
      allow(game).to receive(:route_requires_token?) { |train| train != trains.first }
      built = []
      allow(Engine::Route).to receive(:new).and_wrap_original do |original, *args, **opts|
        original.call(*args, **opts).tap { |route| built << route }
      end
      described_class.new(game).path(trains, corporation, path_timeout: 600)
      tokenless = built.reject { |route| route.visited_stops.any? { |stop| stop.tokened_by?(corporation) } }

      expect(built.map(&:train).uniq).to match_array(trains)
      expect(tokenless.map(&:train).uniq).to eq([trains.first])
    end
  end

  describe '#path with routes passed in' do
    let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374) }
    let(:corporation) { game.round.active_step.current_entity }
    let(:trains) { game.route_trains(corporation).sort_by(&:price) }
    let(:passed_train) { trains.last }
    let(:other_train) { trains.first }
    let(:passed_route) { described_class.new(game).path(trains, corporation).first[passed_train].first }

    def bitfields_overlap?(a, b)
      a.zip(b).any? { |x, y| (x.to_i & y.to_i).nonzero? }
    end

    it "keeps the passed-in route as its train's only candidate and walks the other trains around it" do
      train_routes, timed_out = described_class.new(game).path(trains, corporation, routes: [passed_route])

      expect(timed_out).to be(false)
      expect(train_routes[passed_train].size).to eq(1)
      expect(train_routes[passed_train].first).to equal(passed_route)
      expect(train_routes[other_train]).not_to be_empty
      train_routes[other_train].each do |route|
        expect(route.paths & passed_route.paths).to be_empty
        expect(bitfields_overlap?(route.bitfield, passed_route.bitfield)).to be(false)
      end
    end
  end
end
