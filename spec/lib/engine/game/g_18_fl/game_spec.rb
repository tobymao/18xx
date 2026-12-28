# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G18FL::Game do
  it 'lets every train pay all the stops it may visit' do
    trains = described_class::TRAINS.flat_map { |train| [train, *train[:variants]] }
    rows = trains.flat_map { |train| train[:distance] }

    expect(rows).to all(satisfy { |row| row['pay'] == row['visit'] })
  end

  describe '18FL_game_end_bank' do
    let(:game) { fixture_at_action(537, clear_cache: true) }
    let(:corporation) { game.corporation_by_id('Plant') }
    let(:trains) { game.route_trains(corporation).sort_by(&:price) }
    let(:routes) { Engine::AutoRouter.new(game).path(trains, corporation, path_timeout: 600).first.values.flatten }

    def hex_ids(stops)
      stops.map { |stop| stop.hex.id }
    end

    it 'pays every stop a train may visit, as the general stop search does' do
      general_search = Engine::Game::Base.instance_method(:compute_stops)

      expect(routes).not_to be_empty
      expect(routes.map { |route| hex_ids(route.stops) })
        .to eq(routes.map { |route| hex_ids(general_search.bind_call(game, route)) })
    end

    it 'adds the hotel bonus for each stop with a hotel, except on a 3E' do
      route = routes.max_by(&:revenue)
      stop = route.stops.first
      revenue = game.revenue_for(route, route.stops)
      stop.tile.icons << Engine::Part::Icon.new('18_fl/hotel', corporation.id)

      expect(game.revenue_for(route, route.stops)).to eq(revenue + game.hotel_value)

      allow(route.train).to receive(:variant).and_return({ name: '3E' })
      without_hotels = route.stops.sum { |s| s.route_revenue(route.phase, route.train) }
      expect(game.revenue_for(route, route.stops)).to eq(without_hotels)
    end
  end
end
