# frozen_string_literal: true

require 'spec_helper'
require 'game_manager'

describe GameManager do
  let(:component) { Class.new(Snabberb::Component) { include GameManager } }
  let(:connection) { double('connection') }
  let(:player) { { 'id' => 2 } }
  let(:last_action) { { 'id' => 7, 'created_at' => 100 } }
  let(:game_data) { { 'id' => 31, 'players' => [player], 'actions' => [last_action] } }
  let(:manager) { component.new(nil, game_data: game_data, connection: connection) }

  it 'requests the latest action for players and checks the live game before applying it' do
    game = double('game', id: 31, current_action_id: 7)
    allow(manager).to receive(:store).and_return('game' => game)
    expect(connection).to receive(:subscribe).with('/game/31', -2) do |_, _, &receive|
      receive.call(last_action.dup)
      receive.call('id' => 8)
      receive.call('id' => 10)
      receive.call('type' => 'message')
      allow(game).to receive(:id).and_return(32)
      receive.call('id' => 11)
    end

    received = []
    manager.subscribe_to_game(player) { |_, action, reload| received << [action['id'], reload] }
    expect(received).to eq([[8, false], [10, false], [nil, false]])
  end

  it 'passes a move whose id was already used by an optimistic chat message' do
    game = double('game', id: 31, current_action_id: 8)
    action = { 'id' => 8, 'type' => 'pass', 'created_at' => 101 }
    allow(manager).to receive(:store).and_return('game' => game)
    expect(connection).to receive(:subscribe).with('/game/31', -2) { |_, _, &receive| receive.call(action) }

    expect { |receive| manager.subscribe_to_game(player, &receive) }.to yield_with_args(game, action, true)
  end

  it 'skips the loaded action while viewing history and accepts a different action with that id' do
    game = double('game', id: 31, current_action_id: 6)
    action = last_action.merge('created_at' => 102)
    allow(manager).to receive(:store).and_return('game' => game)
    expect(connection).to receive(:subscribe).with('/game/31', -2) do |_, _, &receive|
      receive.call(last_action.dup)
      receive.call(action)
    end

    expect { |receive| manager.subscribe_to_game(player, &receive) }.to yield_successive_args([game, action, false])
  end

  it 'requests future events for spectators and passes moves they have numbered in local trials' do
    game = double('game', id: 31, current_action_id: 9)
    action = { 'id' => 8, 'created_at' => 101 }
    allow(manager).to receive(:store).and_return('game' => game)
    expect(connection).to receive(:subscribe).with('/game/31', -1) { |_, _, &receive| receive.call(action) }

    expect { |receive| manager.subscribe_to_game({ 'id' => 3 }, &receive) }.to yield_with_args(game, action, false)
  end
end
