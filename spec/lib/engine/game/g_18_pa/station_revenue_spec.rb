# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18PA::Game do
    let(:game) { described_class.new(%w[A B C], id: 1) }
    let(:corporation) { game.corporation_by_id('PRR') }
    let(:home) { corporation.tokens.first.city }
    let(:other_station) { game.corporation_by_id('B&O').tokens.first.city }
    let(:train) { game.trains.find { |candidate| candidate.name == '3' } }
    let(:route) { Route.new(game, game.phase, train) }

    before { train.owner = corporation }

    it 'adds only the running company’s phase bonus to its station' do
      [0, 10, 10, 20, 30].each_with_index do |bonus, index|
        game.phase.next! unless index.zero?
        stops = [home, other_station, game.hex_by_id('G12').tile.towns.first]
        base = stops.sum { |stop| stop.route_revenue(game.phase, train) }
        expect(game.revenue_for(route, stops)).to eq(base + bonus)
      end
    end

    it 'does not multiply the station bonus on a 3D route' do
      4.times { game.phase.next! }
      diesel = game.trains.find { |candidate| candidate.name == '3D' }
      diesel.owner = corporation

      expect(game.revenue_for(Route.new(game, game.phase, diesel), [home])).to eq(70)
    end

    it 'does not award a station bonus for an inactive token' do
      game.phase.next!
      corporation.tokens.first.status = :flipped

      expect(game.revenue_for(route, [home])).to eq(20)
    end

    it 'counts every active station on the route but not off-route stations' do
      game.phase.next!
      second_station = game.hex_by_id('H19').tile.cities.first
      second_station.place_token(corporation, corporation.tokens.last, free: true)

      expect(game.revenue_for(route, [home])).to eq(30)
      expect(game.revenue_for(route, [home, second_station])).to eq(70)
    end
  end
end
