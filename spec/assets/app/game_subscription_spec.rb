# frozen_string_literal: true

require 'spec_helper'
require 'game_manager'

describe GameManager do
  let(:component) { Class.new(Snabberb::Component) { include GameManager } }
  let(:connection) { double('connection') }
  let(:player) { { 'id' => 2 } }
  let(:game_data) { { 'id' => 31, 'players' => [player] } }
  let(:manager) { component.new(nil, game_data: game_data, connection: connection) }

  it 'requests the latest action for players and checks the live game before applying it' do
    game = double('game', id: 31, current_action_id: 7)
    allow(manager).to receive(:store).and_return('game' => game)
    expect(connection).to receive(:subscribe).with('/game/31', -2) do |_, _, &receive|
      receive.call('id' => 7)
      receive.call('id' => 8)
      allow(game).to receive(:current_action_id).and_return(8)
      receive.call('id' => 8)
      receive.call('id' => 10)
      receive.call('type' => 'message')
      allow(game).to receive(:id).and_return(32)
      receive.call('id' => 11)
    end

    received = []
    manager.subscribe_to_game(player) { |_, action| received << action['id'] }
    expect(received).to eq([8, 10, nil])
  end

  it 'only requests future events for spectators' do
    expect(connection).to receive(:subscribe).with('/game/31', -1)
    manager.subscribe_to_game('id' => 3)
  end
end
