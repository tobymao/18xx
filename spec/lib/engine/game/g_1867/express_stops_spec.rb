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
          allow(game).to receive(:optimize_express_stops?).and_return(false)
          expected = game.compute_stops(route)

          allow(game).to receive(:optimize_express_stops?).and_return(true)
          expect(game.compute_stops(route)).to eq(expected)
        end
      end
    end
  end
end
