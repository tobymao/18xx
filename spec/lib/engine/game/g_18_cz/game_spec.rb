# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18CZ::Game do
  let(:data) { JSON.parse(File.read("#{FIXTURES_DIR}/18CZ/2_player_hostseat.json")) }

  it 'lets only the priority deal player lay home track for a large Vaclav corporation' do
    game = Engine::Game.load(data, at_action: 71)
    action = Engine::Action::Base.action_from_h(data['actions'].find { |a| a['id'] == 72 }, game)

    expect(game.active_step).to be_a(Engine::Game::G18CZ::Step::HomeTrack)
    expect(game.current_entity.id).to eq('SX')
    expect(game.active_players.map(&:name)).to eq(['Player 2'])
    expect(game.valid_actors(action).map(&:name)).to eq(['Player 2'])
  end

  it 'lets only the other player place a token for a large Vaclav corporation' do
    game = Engine::Game.load(data, at_action: 73)
    action = Engine::Action::Base.action_from_h(data['actions'].find { |a| a['id'] == 74 }, game)

    expect(game.active_step).to be_a(Engine::Game::G18CZ::Step::HomeToken)
    expect(game.current_entity.id).to eq('SX')
    expect(game.active_players.map(&:name)).to eq(['Player 1'])
    expect(game.valid_actors(action).map(&:name)).to eq(['Player 1'])
  end
end
