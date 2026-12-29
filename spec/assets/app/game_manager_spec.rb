# frozen_string_literal: true

require 'spec_helper'
require 'game_manager'

describe GameManager do
  it 'ignores delayed responses after another action or a change of game' do
    game = double('game', id: 31, current_action_id: 7)
    snapshot = { 'id' => 31, 'actions' => [{ 'id' => 8 }] }
    expect(described_class.newer_game?(game, snapshot)).to be(true)
    expect(described_class.newer_game?(nil, snapshot)).to be_falsey
    expect(described_class.newer_game?(game, snapshot.merge('id' => 32))).to be(false)
    expect(described_class.newer_game?(game, { 'error' => 'Unavailable' })).to be(false)
    [8, 9].each do |id|
      allow(game).to receive(:current_action_id).and_return(id)
      expect(described_class.newer_game?(game, snapshot)).to be(false)
    end
  end
end
