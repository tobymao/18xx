# frozen_string_literal: true

require 'spec_helper'
require 'view/game/route_selector'

describe View::Game::RouteSelector do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:router) { Engine::AutoRouter.new(game) }
  let(:component) do
    described_class.new(nil, game: game, autorouter: router, autorouter_running: true, routes: [double('route')])
  end

  it 'stops a running auto-router and clears it from the store on cleanup' do
    router.running = true

    component.cleanup

    expect(router.running).to be(false)
    expect(component.store).to include(autorouter: nil, autorouter_running: false, routes: [], selected_route: nil)
  end
end
