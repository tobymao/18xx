# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G1837::Game do
  it 'auto-routes goods trains in the last operating round' do
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1837/244293.json')))
    game = Engine::Game.load(data, at_action: 1164).maybe_raise!
    corporation = game.corporation_by_id('UG')
    trains = game.route_trains(corporation)
    trains = %w[3+1 4 4G].map { |name| trains.find { |train| train.name == name } }

    train_routes, timed_out = Engine::AutoRouter.new(game).path(trains, corporation, path_timeout: 30)

    expect(timed_out).to be(false)
    expect(train_routes.to_h { |train, routes| [train.name, routes.size] }).to eq(
      '3+1' => 99,
      '4' => 104,
      '4G' => 315
    )
  end
end
