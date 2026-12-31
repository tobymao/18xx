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

    it 'sorts routes by revenue, then by subsidy' do
      game = Engine::Game.load('public/fixtures/18ESP/18ESP_game_end_second_eight.json', at_action: 162)
      corporation = game.round.current_entity
      train_routes, = described_class.new(game).path(game.route_trains(corporation), corporation, path_timeout: 600)

      train_routes.each_value do |routes|
        earnings = routes.map { |route| [route.revenue, route.subsidy] }

        expect(earnings.uniq.size).to be > earnings.uniq(&:first).size
        expect(earnings).to eq(earnings.sort.reverse)
      end
    end
  end

  describe '#score' do
    let(:game) { Engine::Game.load('public/fixtures/1862/1862_game_end_bank.json', at_action: 104) }
    let(:corporation) { game.round.current_entity }
    let(:router) { described_class.new(game) }
    let(:routes) do
      train_routes, = router.path(game.route_trains(corporation), corporation, path_timeout: 600)
      hexes = [%w[D9 E10 F11], %w[D9 C10]]
      train_routes.values.zip(hexes).map { |candidates, ids| candidates.find { |route| route.hexes.map(&:id) == ids } }
    end

    it 'recalculates subsidies that depend on the other routes' do
      expect(routes.sum(&:subsidy)).to eq(50)

      score = router.score(routes, 1_000, 0)

      expect(game.routes_subsidy(routes)).to eq(40)
      expect(score).to eq((game.routes_revenue(routes) * described_class::REVENUE_WEIGHT) + 40)
    end

    it 'keeps an illegal combination below every legal one' do
      allow(game).to receive(:routes_revenue).and_raise(Engine::GameError, 'illegal')

      expect(router.score(routes, 1_000, 0)).to eq(-1)
    end

    it 'skips the revenue calculation when the estimate cannot beat the best score' do
      allow(game).to receive(:routes_revenue).and_call_original
      best_score = (100 * described_class::REVENUE_WEIGHT) + 40

      expect(router.score(routes, 100, best_score)).to eq(-1)
      expect(game).not_to have_received(:routes_revenue)

      router.score(routes, 100, best_score - 1)
      expect(game).to have_received(:routes_revenue)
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
