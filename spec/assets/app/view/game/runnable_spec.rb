# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'
require 'view/game/runnable'

describe View::Game::Runnable do
  let(:component_class) do
    Class.new(Snabberb::Component) do
      include View::Game::Runnable
    end
  end
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:router) { Engine::AutoRouter.new(game) }
  let(:route) { double('route', touch_node: nil, disambiguate_node: nil) }
  let(:component) do
    component_class.new(nil, game: game, selected_route: route, autorouter: router, autorouter_running: true)
  end

  before do
    router.running = true
    allow(component).to receive(:update)
  end

  def step_actions(actions)
    allow(game).to receive(:active_step).and_return(double('step', current_actions: actions))
  end

  it 'stops a running auto-router when a node is touched on the map' do
    step_actions(['run_routes'])

    component.touch_node(:node)

    expect(route).to have_received(:touch_node).with(:node)
    expect(router.running).to be(false)
    expect(component.store).to include(autorouter: nil, autorouter_running: false)
  end

  it 'stops a running auto-router when a node is disambiguated' do
    step_actions(['run_routes'])

    component.disambiguate_node([:node])

    expect(route).to have_received(:disambiguate_node).with([:node])
    expect(router.running).to be(false)
  end

  it 'leaves the auto-router running when the map click edits no route' do
    step_actions(['lay_tile'])

    component.touch_node(:node)

    expect(route).not_to have_received(:touch_node)
    expect(router.running).to be(true)
  end

  it 'unmarks an autofilled route when a node is touched' do
    step_actions(['run_routes'])
    component.store(:autofilled_routes, [route], skip: true)

    component.touch_node(:node)

    expect(component.store[:autofilled_routes]).to be_empty
  end

  it 'unmarks an autofilled route when a node is disambiguated' do
    step_actions(['run_routes'])
    component.store(:autofilled_routes, [route], skip: true)

    component.disambiguate_node([:node])

    expect(component.store[:autofilled_routes]).to be_empty
  end
end
