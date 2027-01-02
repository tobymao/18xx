# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::AutoRouter do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:corporation) { game.corporations.first }

  def bitfields_overlap?(a, b)
    a.zip(b).any? { |x, y| (x.to_i & y.to_i).nonzero? }
  end

  it 'under MRI, where JS::Error is undefined, lets an error that is not a StandardError escape #compute' do
    allow(game).to receive(:route_trains).and_raise(NotImplementedError, 'missing title hook')

    expect { described_class.new(game).compute(corporation) }.to raise_error(NotImplementedError, 'missing title hook')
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

  describe '#bitfield_from_connection' do
    let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1860/1860_game_end_bank.json')), at_action: 144) }
    let(:corporation) { game.round.current_entity }
    let(:trains) { game.route_trains(corporation) }
    let(:routes) { described_class.new(game).path(trains, corporation).first.values.flatten }
    let(:cowes) { game.hex_by_id('F2').tile }
    let(:city_to_town) { cowes.paths.find { |path| path.city && path.town } }
    let(:town_to_halt) { cowes.paths.find { |path| path.nodes.include?(city_to_town.town) && path.nodes.any?(&:halt?) } }
    let(:chain_paths) { routes.flat_map(&:chains).map { |chain| chain[:paths] } }

    def overlap?(*path_lists)
      router = described_class.new(game)
      hexside_bits = {}
      bitfields = path_lists.map { |paths| router.bitfield_from_connection([{ chain: { paths: paths } }], hexside_bits) }
      bitfields_overlap?(*bitfields)
    end

    it 'lets two routes meet at a town on different track inside one tile' do
      expect(overlap?([city_to_town], [town_to_halt])).to be(false)
    end

    it 'keeps two routes off the same track inside one tile' do
      expect(overlap?([city_to_town], [city_to_town])).to be(true)
    end

    it 'keeps a route off a hexside that a one-path connection uses' do
      paths = chain_paths.find { |candidate| candidate.size > 1 }

      expect(overlap?([paths.first], paths)).to be(true)
    end

    it 'agrees with the overlap rule for every pair of candidate routes' do
      pairs = routes.group_by(&:train).values.combination(2).flat_map { |a, b| a.product(b) }
      allowed, refused = pairs.partition { |a, b| !bitfields_overlap?(a.bitfield, b.bitfield) }

      expect(allowed).not_to be_empty
      expect(refused).not_to be_empty
      allowed.each { |pair| expect { game.check_overlap(pair) }.not_to raise_error }
      refused.each { |pair| expect { game.check_overlap(pair) }.to raise_error(Engine::GameError, /reuse track/) }
    end

    context 'when the last track is shared' do
      let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374) }

      it 'marks both hexsides of the track before it' do
        paths = chain_paths.find { |candidate| candidate.size > 2 }
        allow(game).to receive(:shared_track?) { |path| path == paths.last }
        hexside_bits = {}
        described_class.new(game).bitfield_from_connection([{ chain: { paths: paths } }], hexside_bits)

        expect(hexside_bits.keys).to include(*paths[-2].edges.map(&:id))
        expect(hexside_bits.keys).not_to include(*paths[-1].edges.map(&:id))
      end
    end
  end
end
