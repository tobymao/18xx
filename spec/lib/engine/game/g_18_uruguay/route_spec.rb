# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Uruguay::Game do
  let(:fixture) { File.join(FIXTURES_DIR, '18Uruguay', '18Uruguay_game_end_bankrupt.json') }
  let(:game) { Engine::Game.load(fixture, at_action: 95) }
  let(:step) { game.round.active_step }
  let(:train) { game.route_trains(game.current_entity)[1] }

  def build_route
    route = Engine::Route.new(game, game.phase, train, routes: [])
    route.routes = [route]
    route.touch_node(game.hex_by_id('G3').tile.nodes.first)
    route.touch_node(game.hex_by_id('G1').tile.nodes.first)
    route
  end

  it 'does not offer goods for a route that was only checked for validity' do
    route = build_route

    expect { route.revenue }.to raise_error(Engine::RouteTooLong,
                                            'Need to have goods to run to port')
    expect(step.choices).to be_empty
    expect(step.choices_for_routes([route])).to eq('train#2_G3' => '2 train#2 (G3)')
  end
end
