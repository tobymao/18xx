# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/game/<game_id>/action', :api do
  def post_action(action, user:)
    post_as(user, "/api/game/#{game.id}/action", **action)
  end

  def expect_refusal(action, user:, status:, error:)
    before = game.reload.values.dup
    action_count = game.actions_dataset.count
    response_status, body = post_action(action, user: user)

    expect(response_status).to eq(status)
    expect(body['error']).to match(error)
    expect(game.actions_dataset.count).to eq(action_count)
    expect(game.reload.values).to eq(before)
  end

  context 'with a game from a fixture' do
    let(:fixture) { '1889/314' }
    let(:action_id) { 340 }
    let(:data) { JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json")) }
    let(:users) { data['players'].to_h { |p| [p['id'], create_user("action_spec_#{p['name'].downcase.tr(' ', '_')}")] } }
    let(:actions) { data['actions'].map { |action| with_user_ids(action) } }
    let(:action) { actions.find { |a| a['id'] == action_id } }
    let(:owner) { player(1) }
    let!(:game) do
      settings = data['settings'].merge('player_order' => users.values.map(&:id))
      create_game(owner, players: users.values, title: data['title'], status: 'active', settings: settings).tap do |game|
        save_actions(game, actions.take_while { |a| a['id'] < action_id })
      end
    end

    def player(number)
      users.values[number - 1]
    end

    def with_user_ids(action)
      action.to_h do |key, value|
        case key
        when 'entity'
          [key, action['entity_type'] == 'player' ? users[value].id : value]
        when 'user'
          [key, users[value].id]
        when 'auto_actions'
          [key, value.map { |auto_action| with_user_ids(auto_action) }]
        else
          [key, value]
        end
      end
    end

    def stored(action)
      action.except('id', 'user', 'created_at', 'original_id')
    end

    def save_actions(game, actions)
      now = Time.now
      rows = actions.map do |action|
        {
          game_id: game.id,
          user_id: action['user'] || owner.id,
          action_id: action['id'],
          action: Sequel.pg_jsonb(stored(action)),
          created_at: now,
          updated_at: now,
        }
      end
      Action.dataset.multi_insert(rows)
    end

    [
      ['the first bid', '1889/314', 1, 1, 'Auction Round', 1, [2]],
      ['a train discard', '1889/314', 340, 3, 'Operating Round', 6, [2]],
      ['a par', '18Chesapeake/1277', 78, 3, 'Stock Round', 3, [4]],
      ['a train purchase', '18Chesapeake/1277', 200, 2, 'Operating Round', 4, [2]],
      ['a tile lay', '18Chesapeake/1277', 288, 3, 'Operating Round', 5, [3]],
      ['a token', '18Chesapeake/1277', 308, 5, 'Operating Round', 5, [5]],
      ['routes', '1830/1830_game_end_bank', 466, 2, 'Operating Round', 7, [2]],
      ['a dividend', '1830/1830_game_end_bank', 471, 1, 'Operating Round', 7, [3]],
      ['an undo into the previous round', '1830/1830_game_end_bank', 108, 2, 'Stock Round', 4, [3]],
      ['a redo', '1830/1830_game_end_bank', 408, 1, 'Stock Round', 7, [1]],
      ['a program that buys shares for every player', '1830/1830_game_end_bank', 204, 1, 'Stock Round', 5, [3]],
      ['a program that ends the round', '1846/222264', 28, 1, 'Operating Round', 1, [2]],
      ['a pass for another player', '1889/hs_lhglbbiz_17502', 42, 3, 'Stock Round', 2, [4]],
    ].each do |description, fixture, action_id, submitter, round, turn, acting|
      context "when submitting #{description} (#{fixture} action #{action_id})" do
        let(:fixture) { fixture }
        let(:action_id) { action_id }

        it 'saves the action and updates the game' do
          status, body = post_action(action, user: player(submitter))

          expect(body['error']).to be_nil
          expect(status).to eq(200)

          saved = game.actions_dataset.order(:action_id).last
          expect(saved.action_id).to eq(action_id)
          expect(saved.user_id).to eq(player(submitter).id)
          expect(saved.action.to_h).to eq(stored(action))

          game.reload
          expect(game.status).to eq('active')
          expect(game.round).to eq(round)
          expect(game.turn).to eq(turn)
          expect(game.acting.to_a).to eq(acting.map { |number| player(number).id })
        end
      end
    end

    [
      ['a bankruptcy', '1889/314', 457, 1, false],
      ['a broken bank', '1830/1830_game_end_bank', 654, 3, false],
      ['a player ending it', '1846/222264', 101, 1, true],
    ].each do |description, fixture, action_id, submitter, manually_ended|
      context "when #{description} finishes the game (#{fixture} action #{action_id})" do
        let(:fixture) { fixture }
        let(:action_id) { action_id }

        it 'saves the result' do
          status, = post_action(action, user: player(submitter))

          expect(status).to eq(200)

          game.reload
          expect(game.status).to eq('finished')
          expect(game.finished_at).not_to be_nil
          expect(game.manually_ended).to be(manually_ended)
          expect(game.result.to_h).to eq(data['result'].transform_keys { |id| users[id.to_i].id.to_s })
        end
      end
    end

    context 'when the next action needs another player' do
      it 'broadcasts the action and notifies that player' do
        allow(MessageBus).to receive(:publish)
        post_action(action, user: player(3))

        expect(MessageBus).to have_received(:publish)
          .with("/game/#{game.id}", hash_including('id' => 340, 'type' => 'discard_train'), any_args)
        expect(MessageBus).to have_received(:publish)
          .with('/turn', hash_including(user_ids: [player(2).id], type: 'Your Turn'))
      end
    end

    context 'when the same player acts next' do
      let(:fixture) { '18Chesapeake/1277' }
      let(:action_id) { 288 }

      it 'notifies nobody' do
        allow(MessageBus).to receive(:publish)
        status, = post_action(action, user: player(3))

        expect(status).to eq(200)
        expect(MessageBus).not_to have_received(:publish).with('/turn', any_args)
      end
    end

    context 'when the action is illegal' do
      let(:action_id) { 1 }

      it 'refuses it' do
        expect_refusal(action.merge('price' => 1), user: player(1), status: 500, error: /^Illegal action: /)
      end
    end

    context 'when the auto actions differ from what the server computes' do
      let(:fixture) { '1846/222264' }
      let(:action_id) { 28 }

      it 'refuses missing auto actions' do
        expect_refusal(action.except('auto_actions'), user: player(1), status: 500, error: /Auto actions do not match/)
      end

      it 'refuses extra auto actions' do
        extra = action.merge('auto_actions' => action['auto_actions'] * 2)
        expect_refusal(extra, user: player(1), status: 500, error: /Auto actions do not match/)
      end
    end

    context 'when the action is a message' do
      def message(sender)
        { 'type' => 'message', 'entity' => sender.id, 'entity_type' => 'player', 'message' => 'hello' }
      end

      it 'saves one from the sender without changing whose turn it is' do
        game.update(round: 'Operating Round', turn: 6, acting: [player(3).id])
        status, = post_action(message(player(2)), user: player(2))

        expect(status).to eq(200)
        expect(game.actions_dataset.order(:action_id).last.action.to_h).to eq(message(player(2)))
        expect(game.reload.values).to include(round: 'Operating Round', turn: 6, acting: [player(3).id])
      end

      it 'refuses one sent as another player' do
        expect_refusal(message(player(3)), user: player(2), status: 403, error: /only send messages as yourself/)
      end

      it 'lets the owner send one as another player' do
        status, = post_action(message(player(3)), user: owner)

        expect(status).to eq(200)
      end
    end
  end

  context 'with a game that cannot be played' do
    let(:owner) { create_user('action_spec_owner') }
    let(:action) { { 'type' => 'message', 'entity' => owner.id, 'entity_type' => 'player', 'message' => 'hello' } }

    {
      'new' => [{}, 'Game has not started'],
      'archived' => [{ finished_at: Time.at(0) }, 'Archived games cannot be changed.'],
    }.each do |game_status, (params, error)|
      context "because it is #{game_status}" do
        let(:game) { create_game(owner, status: game_status, **params) }

        it 'refuses the action' do
          expect_refusal(action, user: owner, status: 400, error: error)
        end
      end
    end
  end

  context 'with a pinned game' do
    let(:owner) { create_user('action_spec_owner') }
    let(:player) { create_user('action_spec_player') }
    let!(:game) do
      create_game(owner, players: [owner, player], status: 'active', settings: { seed: 1, pin: 'abc123' })
    end
    let(:action) { { 'type' => 'pass', 'entity' => owner.id, 'entity_type' => 'player', 'id' => 1, 'meta' => meta } }
    let(:meta) do
      {
        'game_result' => {},
        'game_status' => 'active',
        'active_players' => [player.id],
        'turn' => 2,
        'round' => 'Stock Round',
      }
    end

    it 'saves the action and takes the game state from the metadata' do
      status, = post_action(action, user: owner)

      expect(status).to eq(200)
      expect(game.actions_dataset.first.action.to_h).to eq(action.slice('type', 'entity', 'entity_type'))
      expect(game.reload.values).to include(status: 'active', round: 'Stock Round', turn: 2, acting: [player.id])
    end

    it 'broadcasts the action with its id and without the metadata' do
      broadcasts = []
      allow(MessageBus).to receive(:publish) { |channel, data| broadcasts << [channel, data] }
      post_action(action.merge('_client_id' => 'client'), user: owner)

      expected = action.except('meta').merge('user' => owner.id, :_client_id => 'client')
      expect(broadcasts).to eq([["/game/#{game.id}", expected]])
    end

    it 'refuses an action without metadata' do
      expect_refusal(action.except('meta'), user: owner, status: 400, error: 'Game missing metadata')
    end

    it 'refuses an action that skips an id' do
      expect_refusal(action.merge('id' => 2), user: owner, status: 400, error: 'Game out of sync')
    end

    {
      'user ids' => ->(user) { user.id.to_s },
      'player names' => :name.to_proc,
    }.each do |description, key|
      it "saves the result of a finished game by user id when it is sent by #{description}" do
        result = { key.call(owner) => 500, key.call(player) => 400 }
        finished = meta.merge('game_status' => 'finished', 'game_result' => result, 'manually_ended' => false)
        status, = post_action(action.merge('meta' => finished), user: owner)

        expect(status).to eq(200)

        game.reload
        expect(game.status).to eq('finished')
        expect(game.finished_at).not_to be_nil
        expect(game.manually_ended).to be(false)
        expect(game.result.to_h).to eq(owner.id.to_s => 500, player.id.to_s => 400)
      end
    end
  end
end
