# frozen_string_literal: true

require 'spec_helper'
require 'view/game/history_controls'

describe View::Game::HistoryControls do
  let(:game) { Engine::Game::G1889::Game.new({ 1 => 'a', 2 => 'b' }, id: 1, seed: 1) }
  let(:review) { 'Review from My Last Turn' }
  let(:game_data) { { 'actions' => actions } }
  let(:actions) do
    [
      { 'id' => 1, 'type' => 'bid', 'entity' => 1, 'entity_type' => 'player', 'user' => 1 },
      { 'id' => 2, 'type' => 'pass', 'entity' => 2, 'entity_type' => 'player', 'user' => 2 },
      { 'id' => 3, 'type' => 'lay_tile', 'entity' => 'AR', 'entity_type' => 'corporation', 'user' => 1 },
      { 'id' => 4, 'type' => 'lay_tile', 'entity' => 'AR', 'entity_type' => 'corporation', 'user' => 2 },
      { 'id' => 5, 'type' => 'message', 'entity' => 1, 'entity_type' => 'player', 'user' => 1, 'message' => 'hi' },
      { 'id' => 6, 'type' => 'pass', 'entity' => 1, 'entity_type' => 'player', 'user' => 1 },
      { 'id' => 7, 'type' => 'undo', 'entity' => 1, 'entity_type' => 'player', 'user' => 1 },
      { 'id' => 8, 'type' => 'run_routes', 'entity' => '1', 'entity_type' => 'minor', 'user' => 1 },
      { 'id' => 9, 'type' => 'pass', 'entity' => 2, 'entity_type' => 'player', 'user' => 2 },
      { 'id' => 10, 'type' => 'pass', 'entity' => 2, 'entity_type' => 'player', 'user' => 2 },
    ]
  end

  def links(user_id: 1, cursor: nil, current: game)
    allow(Lib::Params).to receive(:[]).with('action').and_return(cursor&.to_s)
    component = described_class.new(
      nil,
      game: current,
      game_data: game_data,
      user: user_id && { 'id' => user_id },
      app_route: '/game/1',
      round_history: [],
    )
    found = {}
    allow(component).to receive(:h) do |tag, props = {}, _children = nil|
      found[props[:children]] = props[:href][/action=(\d+)/, 1]&.to_i || :live if tag == View::Link
    end
    component.render
    found
  end

  describe 'stepping through the actions of a game' do
    before { allow(game).to receive(:last_game_action_id).and_return(10) }

    it 'reviews from the last move the user submitted, whoever it was for' do
      expect(links[review]).to eq(8)
      expect(links(cursor: 9)[review]).to eq(8)
      expect(links(cursor: 0)[review]).to eq(8)
    end

    it 'leaves out the review link at that move' do
      expect(links(cursor: 8)).not_to include(review)
    end

    context 'when only messages and undone moves follow the last move' do
      before do
        actions << { 'id' => 11, 'type' => 'message', 'user' => 1, 'message' => 'hi' }
        actions << { 'id' => 12, 'type' => 'pass', 'user' => 1 }
        actions << { 'id' => 13, 'type' => 'undo', 'user' => 1 }
      end

      it 'leaves out the review link for the player who made it' do
        expect(links(user_id: 2)).not_to include(review)
        expect(links(user_id: 2, cursor: 4)).not_to include(review)
      end

      it 'returns to the live game from the move before it' do
        expect(links(cursor: 9)).to include('>' => :live)
      end
    end

    it 'leads back to the live game when every move was undone' do
      actions.replace([{ 'id' => 1, 'type' => 'pass', 'user' => 1 }, { 'id' => 2, 'type' => 'undo', 'user' => 1 }])
      expect(links(cursor: 1)).to include('>' => :live)
      expect(links(cursor: 1)).not_to include(review)
    end

    it 'offers no forward link outside history' do
      expect(links).not_to include('>')
    end

    it 'steps through all moves but undone ones and messages' do
      expect(links['<']).to eq(9)
      expect(links(cursor: 8)['<']).to eq(4)
      expect(links(cursor: 4)['>']).to eq(8)
      expect(links(cursor: 1)['<']).to eq(0)
    end

    it 'steps back to the start of an earlier round, also when the last move started one' do
      allow(game).to receive(:round_history).and_return([0, 4, 10])
      expect(links['<<']).to eq(4)
      expect(links(cursor: 10)['<<']).to eq(4)
      expect(links(cursor: 4)['<<']).to eq(0)
    end

    it 'steps back to the last moves that worked in a broken game' do
      allow(game).to receive_messages(exception: Engine::GameError.new('broken'), last_processed_action: 8,
                                      last_game_action_id: 8, round_history: [0, 4])
      [nil, 9, 10].each do |cursor|
        expect(links(cursor: cursor)).to include('<<' => 4, '<' => 8)
        expect(links(cursor: cursor)).not_to include('>')
      end
    end

    it 'includes moves submitted by an owner who is not playing' do
      actions[3]['user'] = 3
      expect(links(user_id: 3)[review]).to eq(4)
    end

    it 'is hidden from spectators, visitors and hotseat games' do
      expect(links(user_id: 3, cursor: 4)).not_to include(review)
      expect(links(user_id: nil, cursor: 4)).not_to include(review)

      game_data[:mode] = :hotseat
      expect(links(cursor: 4)).not_to include(review)
      expect(links(cursor: 4)).to include('<', '>')
    end
  end

  describe 'moves made since the page was loaded' do
    let(:actions) { [] }

    def play(current, action)
      played = current.process_action(action).maybe_raise!
      actions << action.to_h.merge('user' => action.entity.id)
      played
    end

    it 'includes them, also after an undo' do
      played = game
      4.times { played = play(played, Engine::Action::Pass.new(played.current_entity)) }
      expect(actions.map { |action| action['user'] }).to eq([1, 2, 1, 2])
      expect(links(current: played)).to include('<' => 3, review => 3)

      undone = play(played, Engine::Action::Undo.new(played.current_entity))
      expect(links(current: undone)).to include('<' => 2)
      expect(links(current: undone)).not_to include(review)
      expect(links(current: undone, user_id: 2)).to include(review => 2)
    end
  end
end
