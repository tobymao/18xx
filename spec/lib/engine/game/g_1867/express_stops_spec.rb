# frozen_string_literal: true

require 'spec_helper'

describe '1861 and 1867 express train stops' do
  [
    ['1861/bank_breaks_then_final_phase', 740, %w[H8 D14 G15 L12 Q3], 660],
    ['1867/nationalization_cash', 627, %w[F16 E17 L12 O7 D2], 760],
  ].each do |fixture, action_id, expected_hexes, expected_revenue|
    context fixture do
      let(:data) { JSON.parse(File.read(File.join(FIXTURES_DIR, "#{fixture}.json"))) }
      let(:game) { Engine::Game.load(data, at_action: action_id - 1, strict: true).maybe_raise! }
      let(:action) { data['actions'].find { |entry| entry['id'] == action_id } }
      let(:route) { Engine::Action::RunRoutes.from_h(action, game).routes.find { |r| r.train.name == '5+5E' } }

      it 'preserves the recorded paying stops and revenue' do
        stops = game.compute_stops(route)

        expect(stops.map { |stop| stop.hex.name }).to eq(expected_hexes)
        expect(game.revenue_for(route, stops)).to eq(expected_revenue)
      end

      it 'matches exhaustive selection for different stop orders, token locations and bonus pairs' do
        visits = route.visited_stops
        candidates = [visits, visits.reverse, visits.reject { |stop| stop.tokened_by?(route.corporation) }]
        visits.each { |stop| candidates << (visits - [stop]) }

        candidates.each do |stops|
          allow(route).to receive(:visited_stops).and_return(stops)
          allow(game).to receive(:express_candidates) { |_, optional, _| optional }
          expected = game.compute_stops(route)

          allow(game).to receive(:express_candidates).and_call_original
          expect(game.compute_stops(route)).to eq(expected)
        end
      end

      it 'also prunes a regular train when it has many optional stops to choose from' do
        train = game.trains.find { |t| t.name == '5' }
        cities = route.visited_stops.select(&:city?)
        token = cities.find { |stop| stop.tokened_by?(route.corporation) }
        visits = [token] + (cities - [token]).first(1) + game.hexes.flat_map { |hex| hex.tile.towns }.first(7)
        ordinary_route = instance_double(Engine::Route, train: train, corporation: route.corporation, phase: game.phase,
                                                        hexes: visits.map(&:hex), visited_stops: visits)

        allow(game).to receive(:express_candidates) { |_, optional, _| optional }
        expected = game.compute_stops(ordinary_route)

        expect(game).to receive(:express_candidates).and_call_original
        expect(game.compute_stops(ordinary_route)).to eq(expected)
      end
    end
  end

  context '1864 Forty-Niner bonuses' do
    let(:game) { Engine::Game::G1864::Game.new(%w[A B C], seed: 1) }
    let(:corporation) { game.corporations.first }
    let(:train) { game.trains.find { |t| t.name == '5+5E' } }

    it 'keeps the lower-paying cities needed to complete the Forty-Niner bonus' do
      bonus_hexes = %w[E28 F27 F19 G14 G2]
      other_hexes = %w[B11 D5 D11 G20 K12 D13 D15 I8]
      game.hex_by_id('F19').lay(game.tiles.find { |tile| tile.color == :yellow && tile.cities.one? })
      visits = (bonus_hexes + other_hexes).map { |id| game.hex_by_id(id).tile.stops.first }
      visits.each do |stop|
        allow(stop).to receive(:route_revenue).and_return(bonus_hexes.include?(stop.hex.id) ? 30 : 40)
        allow(stop).to receive(:tokened_by?).with(corporation).and_return(stop.hex.id == 'F27')
      end
      route = instance_double(Engine::Route, train: train, corporation: corporation, phase: game.phase,
                                             hexes: visits.map(&:hex), visited_stops: visits)
      allow(game).to receive(:express_candidates) { |_, optional, _| optional }
      expected = game.compute_stops(route)
      expect(expected.map { |stop| stop.hex.id }).to match_array(bonus_hexes)

      expect(game).to receive(:express_candidates).and_call_original
      expect(game.compute_stops(route)).to eq(expected)
    end
  end
end
