# frozen_string_literal: true

require 'spec_helper'
require 'game_manager'

describe GameManager do
  it 'compares sealed snapshots with confirmed actions and accepts ordinary reloads' do
    game = double('game', id: 31, current_action_id: 8)
    snapshot = { 'id' => 31, 'actions' => [{ 'id' => 8 }] }
    expect(described_class.game_snapshot_for?(game, snapshot, after: 7)).to be(true)
    expect(described_class.game_snapshot_for?(game, snapshot, after: 8)).to be(false)
    expect(described_class.game_snapshot_for?(game, snapshot, after: 9)).to be(false)
    expect(described_class.game_snapshot_for?(game, snapshot)).to be(true)
    expect(described_class.game_snapshot_for?(nil, snapshot)).to be(false)
    expect(described_class.game_snapshot_for?(game, snapshot.merge('id' => 32))).to be(false)
    expect(described_class.game_snapshot_for?(game, snapshot.merge('error' => 'Unavailable'))).to be(false)
  end

  it 'only advances the confirmed action id across a contiguous history' do
    component = double('component', store: { 'confirmed_action_id' => 7 })
    expect(component).not_to receive(:store).with(:confirmed_action_id, 9, skip: true)
    described_class.confirm_action(component, 9)

    expect(component).to receive(:store).with(:confirmed_action_id, 8, skip: true)
    described_class.confirm_action(component, 8)
  end
end
