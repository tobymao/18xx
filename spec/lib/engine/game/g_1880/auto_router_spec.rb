# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G1880::Game do
  it 'auto-routes a multi-row distance train in the last operating round' do
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1880/1.json')))
    game = Engine::Game.load(data, at_action: 823).maybe_raise!
    corporation = game.corporation_by_id('HKR')
    trains = game.route_trains(corporation)

    train_routes, timed_out = Engine::AutoRouter.new(game).path(trains, corporation, path_timeout: 30)

    expect(timed_out).to be(false)
    expect(train_routes[trains.first].size).to eq(3596)
  end
end
