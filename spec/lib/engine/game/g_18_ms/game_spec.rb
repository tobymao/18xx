# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18MS::Game do
  describe 14_375 do
    let(:fixture) { JSON.parse(File.read('public/fixtures/18MS/14375.json')) }
    let(:run_routes) { fixture['actions'].find { |action| action['id'] == 143 } }

    it 'only makes rusting trains unbuyable after routes are submitted' do
      game = fixture_at_action(142, clear_cache: true)
      train = game.train_by_id('2+-3')
      ic = game.corporation_by_id('IC')
      routes = Engine::Action::RunRoutes.h_to_args(run_routes, game)[:routes]

      expect(game.routes_revenue(routes)).to eq(100)
      expect(train.buyable).to be(true)
      expect(game.depot.other_trains(ic)).to include(train)

      game.process_action(run_routes)

      expect(train.buyable).to be(false)
      expect(game.depot.other_trains(ic)).not_to include(train)
    end
  end
end
