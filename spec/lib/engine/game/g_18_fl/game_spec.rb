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
    let(:game) { fixture_at_action(537) }
    let(:corporation) { game.corporation_by_id('Plant') }
    let(:trains) { game.route_trains(corporation) }
    let(:routes) { Engine::AutoRouter.new(game).path(trains, corporation, path_timeout: 600).first.values.flatten }

    it 'pays every stop a train may visit, as the general stop search does' do
      general_search = Engine::Game::Base.instance_method(:compute_stops)

      expect(routes).not_to be_empty
      expect(routes.map(&:stops)).to eq(routes.map { |route| general_search.bind_call(game, route) })
    end
  end
end
