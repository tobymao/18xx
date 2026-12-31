# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Ireland::Game do
  let(:data) do
    {
      'id' => 'hs_mosignpx_1700474889',
      'title' => '18Ireland',
      'players' => [
        { 'id' => 0, 'name' => 'Player 1' },
        { 'id' => 1, 'name' => 'Player 2' },
        { 'id' => 2, 'name' => 'Player 3' },
      ],
      'settings' => { 'optional_rules' => [], 'seed' => '' },
      'actions' => [
        { 'type' => 'bid', 'entity' => 0, 'entity_type' => 'player', 'id' => 1, 'company' => 'DAR', 'price' => 20 },
        { 'type' => 'bid', 'entity' => 1, 'entity_type' => 'player', 'id' => 2, 'company' => 'DR', 'price' => 30 },
        { 'type' => 'bid', 'entity' => 2, 'entity_type' => 'player', 'id' => 3, 'company' => 'BoW', 'price' => 40 },
        { 'type' => 'pass', 'entity' => 0, 'entity_type' => 'player', 'id' => 4 },
        { 'type' => 'pass', 'entity' => 1, 'entity_type' => 'player', 'id' => 5 },
        { 'type' => 'pass', 'entity' => 2, 'entity_type' => 'player', 'id' => 6 },
        { 'type' => 'bid', 'entity' => 0, 'entity_type' => 'player', 'id' => 7, 'corporation' => 'LER', 'price' => 100 },
        { 'type' => 'bid', 'entity' => 1, 'entity_type' => 'player', 'id' => 8, 'corporation' => 'LER', 'price' => 105 },
      ],
    }
  end

  it 'replays the initial auction and first stock round after loading from actions' do
    game = Engine::Game.load(data)

    expect(game.exception).to be_nil
    expect(game.round).to be_a(Engine::Round::Stock)
    expect(game.active_step).to be_a(Engine::Game::G18Ireland::Step::BuySellParShares)
    expect(game.actions.size).to eq(8)
    expect(game.current_entity.name).to eq('Player 3')
  end

  it 'allows undoing and redoing during the first stock round' do
    game = Engine::Game.load(data)

    game = game.process_action(Engine::Action::Undo.new(game.current_entity)).maybe_raise!

    expect(game.round).to be_a(Engine::Round::Stock)
    expect(game.actions.size).to eq(7)
    expect(game.current_entity.name).to eq('Player 2')
    expect(game.undo_possible).to be(true)
    expect(game.redo_possible).to be(true)

    game = game.process_action(Engine::Action::Redo.new(game.current_entity)).maybe_raise!

    expect(game.actions.size).to eq(8)
    expect(game.current_entity.name).to eq('Player 3')
    expect(game.redo_possible).to be(false)
  end
end
