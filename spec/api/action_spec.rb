# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/game/<game_id>/action', :api do
  def post_action(action, user:)
    post_as(user, "/api/game/#{game.id}/action", **action)
  end

  def message(sender)
    { 'type' => 'message', 'entity' => sender.id, 'entity_type' => 'player', 'message' => 'hello' }
  end

  def expect_success(action, user:)
    status, body = post_action(action, user: user)

    expect(body['error']).to be_nil
    expect(status).to eq(200)
  end

  def broadcasts(action, user:)
    sent = {}
    allow(MessageBus).to receive(:publish) { |channel, data| sent[channel] = data }
    expect_success(action, user: user)
    sent
  end

  def expect_finished(result:, manually_ended:)
    game.reload
    expect(game.status).to eq('finished')
    expect(game.finished_at).not_to be_nil
    expect(game.manually_ended).to be(manually_ended)
    expect(game.result.to_h).to eq(result)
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
    let(:action_id) { 1 }
    let(:data) { JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json")) }
    let(:users) { data['players'].to_h { |p| [p['id'], create_user("action_spec_#{p['id']}")] } }
    let(:actions) { data['actions'].map { |action| with_user_ids(action.except('original_id')) } }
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
      action.except('id', 'user', 'created_at')
    end

    def without_auto_action_times(action)
      return action unless action['auto_actions']

      action.merge('auto_actions' => action['auto_actions'].map { |auto_action| auto_action.except('created_at') })
    end

    def save_actions(game, actions)
      now = Time.now
      rows = actions.map do |action|
        {
          game_id: game.id,
          user_id: action['user'] || (action['entity_type'] == 'player' ? action['entity'] : owner.id),
          action_id: action['id'],
          action: Sequel.pg_jsonb(stored(action)),
          created_at: now,
          updated_at: now,
        }
      end
      Action.dataset.multi_insert(rows)
    end

    [
      ['the first bid', '1889/314', 1, { by: 1, round: 'Auction Round', turn: 1, acting: 2 }],
      ['a train discard', '1889/314', 340, { by: 3, round: 'Operating Round', turn: 6, acting: 2 }],
      ['a par', '18Chesapeake/1277', 78, { by: 3, round: 'Stock Round', turn: 3, acting: 4 }],
      ['a train purchase', '18Chesapeake/1277', 200, { by: 2, round: 'Operating Round', turn: 4, acting: 2 }],
      ['a tile lay', '18Chesapeake/1277', 288, { by: 3, round: 'Operating Round', turn: 5, acting: 3 }],
      ['a token', '18Chesapeake/1277', 308, { by: 5, round: 'Operating Round', turn: 5, acting: 5 }],
      ['routes', '1830/1830_game_end_bank', 466, { by: 2, round: 'Operating Round', turn: 7, acting: 2 }],
      ['a dividend', '1830/1830_game_end_bank', 471, { by: 1, round: 'Operating Round', turn: 7, acting: 3 }],
      ['an undo into the previous round', '1830/1830_game_end_bank', 108, { by: 2, round: 'Stock Round', turn: 4, acting: 3 }],
      ['a redo', '1830/1830_game_end_bank', 408, { by: 1, round: 'Stock Round', turn: 7, acting: 1 }],
      ['a program buying for every player', '1830/1830_game_end_bank', 204, { by: 1, round: 'Stock Round', turn: 5, acting: 3 }],
      ['a program that ends the round', '1846/222264', 28, { by: 1, round: 'Operating Round', turn: 1, acting: 2 }],
      ['a pass for another player', '1889/hs_lhglbbiz_17502', 42, { by: 3, round: 'Stock Round', turn: 2, acting: 4 }],
    ].each do |description, fixture, action_id, expected|
      context "when submitting #{description} (#{fixture} action #{action_id})" do
        let(:fixture) { fixture }
        let(:action_id) { action_id }

        it 'saves the action and updates the game' do
          expect_success(action, user: player(expected[:by]))

          saved = game.actions_dataset.last
          expect(saved.action_id).to eq(action_id)
          expect(saved.user_id).to eq(player(expected[:by]).id)
          expect(without_auto_action_times(saved.action.to_h)).to eq(without_auto_action_times(stored(action)))
          expect(game.reload.values)
            .to include(status: 'active', **expected.slice(:round, :turn), acting: [player(expected[:acting]).id])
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

        it 'saves the result and tells every player' do
          sent = broadcasts(action, user: player(submitter))

          expect(sent['/turn']).to include(user_ids: users.values.map(&:id), type: 'Game Finished', force: true)
          expect_finished(
            result: data['result'].transform_keys { |id| users[id.to_i].id.to_s },
            manually_ended: manually_ended,
          )
        end

        it 'reopens the game when that is undone' do
          expect_success(action, user: player(submitter))
          expect_success({ 'type' => 'undo', 'entity' => owner.id, 'entity_type' => 'player', 'id' => action_id + 1 },
                         user: owner)

          expect(game.reload.values).to include(status: 'active', finished_at: nil, manually_ended: nil)
          expect(game.result.to_h).to eq({})
        end
      end
    end

    context 'when the next action needs another player' do
      it 'broadcasts the action and notifies that player' do
        sent = broadcasts(action, user: player(1))

        expect(sent["/game/#{game.id}"]).to include('id' => 1, 'type' => 'bid')
        expect(sent['/turn'])
          .to include(user_ids: [player(2).id], type: 'Your Turn', force: false, game_url: end_with("/game/#{game.id}"))
      end
    end

    context 'when the action names another user as its submitter' do
      let(:fixture) { '1889/hs_lhglbbiz_17502' }
      let(:action_id) { 42 }

      it 'broadcasts it as sent by the real one' do
        sent = broadcasts(action.merge('user' => player(1).id), user: player(3))

        expect(sent["/game/#{game.id}"]).to include('user' => player(3).id)
      end
    end

    context 'when the user is not in the game' do
      it 'refuses the action' do
        expect_refusal(action, user: create_user('action_spec_stranger'), status: 401, error: /not authorized/)
      end
    end

    context 'when the same player acts next' do
      let(:fixture) { '18Chesapeake/1277' }
      let(:action_id) { 288 }

      it 'notifies nobody' do
        allow(MessageBus).to receive(:publish)
        expect_success(action, user: player(3))

        expect(MessageBus).not_to have_received(:publish).with('/turn', any_args)
      end
    end

    context 'when the action is illegal' do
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

    context 'when the client sends timestamps' do
      let(:fixture) { '1846/222264' }
      let(:action_id) { 28 }

      it 'uses the time received for the action, its auto actions, and the response' do
        submitted = action.merge('created_at' => 5)
        submitted['auto_actions'] = action['auto_actions'].map { |auto_action| auto_action.merge('created_at' => 6) }
        old_times = game.actions(reload: true).map(&:created_at_ts)

        sent = {}
        allow(MessageBus).to receive(:publish) { |channel, data| sent[channel] = data }
        status, body = post_action(submitted, user: player(1))

        expect(status).to eq(200)
        saved = game.actions_dataset.last
        now = Time.now.to_i
        expect(saved.created_at_ts).to be_within(5).of(now)
        expect(saved.action.to_h).not_to have_key('created_at')
        saved_auto_times = saved.action['auto_actions'].map { |auto_action| auto_action['created_at'] }
        expect(saved_auto_times).to all(be_within(5).of(now))
        expect(saved_auto_times).not_to include(6)

        broadcasted = sent["/game/#{game.id}"]
        expect(broadcasted['created_at']).to eq(saved.created_at_ts)
        expect(broadcasted['auto_actions'].map { |auto_action| auto_action['created_at'] }).to eq(saved_auto_times)
        expect(body['action']['created_at']).to eq(saved.created_at_ts)
        expect(body['action']['auto_actions'].map { |auto_action| auto_action['created_at'] }).to eq(saved_auto_times)

        new_times = game.reload.actions.map(&:created_at_ts)
        expect(new_times.first(old_times.size)).to eq(old_times)
        expect(new_times.last).to eq(saved.created_at_ts)
      end
    end

    context 'when the action is a message' do
      it 'saves one from the sender without changing whose turn it is' do
        state = { round: 'Auction Round', turn: 1, acting: [player(1).id] }
        game.update(state)
        expect_success(message(player(2)), user: player(2))

        expect(game.actions_dataset.last.action.to_h).to eq(message(player(2)))
        expect(game.reload.values).to include(state)
      end

      {
        'hello' => [],
        'hello @all' => [1, 3],
        'hello @action_spec_344' => [3],
      }.each do |text, pinged|
        it "notifies #{pinged.empty? ? 'nobody' : "player #{pinged.join(' and ')}"} about '#{text}'" do
          turn = broadcasts(message(player(2)).merge('message' => text), user: player(2))['/turn']

          expect(turn&.dig(:user_ids).to_a).to match_array(pinged.map { |number| player(number).id })
        end
      end

      it 'refuses one sent as another player' do
        expect_refusal(message(player(3)), user: player(2), status: 403, error: /only send messages as yourself/)
      end

      it 'lets the owner send one as another player' do
        expect_success(message(player(3)), user: owner)
      end

      it 'uses the time received instead of the sender timestamp' do
        sent = {}
        allow(MessageBus).to receive(:publish) { |channel, data| sent[channel] = data }
        status, body = post_action(message(player(2)).merge('created_at' => 5), user: player(2))

        expect(status).to eq(200)
        saved = game.actions_dataset.last
        expect(sent["/game/#{game.id}"]['created_at']).to eq(saved.created_at_ts)
        expect(body['action']['created_at']).to eq(saved.created_at_ts)
      end
    end

    context 'when the action is from an out-of-date page' do
      let(:fixture) { '1848/101' }
      let(:action_id) { 159 }

      it 'refuses it, even after undos' do
        expect_refusal(action.merge('id' => 154), user: player(1), status: 400, error: /Game out of sync/)
      end

      it 'refuses a move that follows a refused one' do
        next_action = action.merge('id' => 159, 'unsaved_actions' => [action.merge('id' => 158)])
        expect_refusal(next_action, user: player(1), status: 400, error: /Game out of sync/)
      end
    end

    context 'when a refused move is of the same type as the one saved from another device' do
      let(:fixture) { '18Chesapeake/1277' }
      let(:action_id) { 295 }

      it 'refuses the refused move and the one that follows it' do
        expect_success(action.merge('kind' => 'withhold'), user: player(2))
        expect_refusal(action, user: player(2), status: 400, error: /Game out of sync/)

        pass = actions.find { |a| a['id'] == 296 }.merge('unsaved_actions' => [action])
        expect_refusal(pass, user: player(2), status: 400, error: /Game out of sync/)
      end
    end

    context 'when moves are sent before the previous ones are saved' do
      let(:fixture) { '18Chesapeake/1277' }
      let(:action_id) { 200 }
      let(:quick_actions) { actions.select { |a| a['id'] >= 200 && a['id'] <= 202 } }

      def follow(count)
        quick_actions[count].merge('unsaved_actions' => quick_actions.first(count))
      end

      def undo_to_first
        {
          'type' => 'undo',
          'entity' => 'LV',
          'entity_type' => 'corporation',
          'action_id' => 200,
          'id' => 202,
          'unsaved_actions' => quick_actions.first(2),
        }
      end

      it 'accepts them in order, with an unseen message in between' do
        expect_success(follow(0), user: player(2))
        expect_success(message(player(3)), user: player(3))
        expect_success(follow(1), user: player(2))
        expect_success(follow(2), user: player(2))
        expect(stored(game.actions_dataset.order(:action_id).last.to_h)).to include(stored(quick_actions.last))
      end

      it 'accepts an undo to one of them' do
        expect_success(follow(0), user: player(2))
        expect_success(follow(1), user: player(2))
        expect_success(undo_to_first, user: player(2))
      end

      it 'refuses an undo to one of them when an unseen message took its id' do
        expect_success(message(player(3)), user: player(3))
        expect_success(follow(0), user: player(2))
        expect_success(follow(1), user: player(2))
        expect_refusal(undo_to_first, user: player(2), status: 400, error: /Game out of sync/)
      end

      it 'refuses one that arrives before the move it follows' do
        expect_refusal(follow(1), user: player(2), status: 400, error: /Game out of sync/)
      end
    end

    context 'when the last two active players act at the same time' do
      let(:fixture) { 'RollingStock/108770' }
      let(:action_id) { 507 }

      it 'accepts the second action' do
        expect_success(action.merge('id' => 506), user: player(1))
        expect(game.actions_dataset.order(:action_id).last.action_id).to eq(507)
      end

      it 'refuses an undo' do
        undo = { 'type' => 'undo', 'entity' => player(1).id, 'entity_type' => 'player', 'id' => 506 }
        expect_refusal(undo, user: player(1), status: 400, error: /Game out of sync/)
      end
    end

    context 'when players could act at the same time before the step changed' do
      let(:fixture) { 'RollingStock/108770' }
      let(:action_id) { 224 }

      it 'refuses a move from the earlier step' do
        stale = { 'type' => 'pass', 'entity' => player(1).id, 'entity_type' => 'player', 'id' => 221 }
        expect_refusal(stale, user: player(1), status: 400, error: /Game out of sync/)
      end
    end

    context 'when sending a message from an out-of-date page' do
      let(:fixture) { '18Chesapeake/1277' }
      let(:action_id) { 288 }

      it 'accepts it' do
        expect_success(message(player(2)).merge('id' => 1), user: player(2))
        expect(game.actions_dataset.order(:action_id).last.action_id).to eq(288)
      end

      it 'does not count a message or a log entry as a missed move' do
        log = message(player(2)).merge('type' => 'log', 'id' => 289)
        save_actions(game, [message(player(2)).merge('id' => 288), log])
        expect_success(action.merge('id' => 288), user: player(3))
      end
    end

    context 'when a message has auto actions' do
      let(:fixture) { '1867/21268' }
      let(:action_id) { 202 }

      it 'counts it as a missed move' do
        pass = { 'type' => 'pass', 'entity' => 'TN', 'entity_type' => 'corporation' }
        expect_success(action.merge('auto_actions' => [pass]), user: player(2))
        expect_refusal(pass.merge('id' => 202), user: player(3), status: 400, error: /Game out of sync/)
      end
    end

    context 'when a saved program did not move the game' do
      let(:fixture) { '1830/1830_game_end_bank' }
      let(:action_id) { 401 }

      it 'does not count it as a missed move' do
        expect_success(action.merge('id' => 399), user: player(3))
      end
    end

    context 'when setting a program with auto actions' do
      let(:fixture) { '1846/222264' }
      let(:action_id) { 28 }

      it 'counts it as a missed move' do
        expect_success(action, user: player(1))
        next_action = actions.find { |a| a['id'] == 29 }
        expect_refusal(next_action.merge('id' => 28), user: player(1), status: 400, error: /Game out of sync/)
      end
    end
  end

  context 'with a game that cannot be played' do
    let(:owner) { create_user('action_spec_owner') }

    {
      'new' => 'Game has not started',
      'archived' => 'Archived games cannot be changed.',
    }.each do |game_status, error|
      context "because it is #{game_status}" do
        let(:game) { create_game(owner, status: game_status) }

        it 'refuses the action' do
          expect_refusal(message(owner), user: owner, status: 400, error: error)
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
      expect_success(action, user: owner)

      expect(game.actions_dataset.first.action.to_h).to eq(action.slice('type', 'entity', 'entity_type'))
      expect(game.reload.values).to include(status: 'active', round: 'Stock Round', turn: 2, acting: [player.id])
    end

    it 'broadcasts the action with its id and real submitter, and without the metadata' do
      others_turn = meta.merge('active_players' => [owner.id])
      forged = { '_client_id' => 'client', 'user' => owner.id, 'created_at' => 5, 'meta' => others_turn }
      sent = broadcasts(action.merge(forged), user: player)

      saved = game.actions_dataset.first
      expected = action.except('meta').merge('user' => player.id, 'created_at' => saved.created_at_ts, :_client_id => 'client')
      expect(sent).to eq("/game/#{game.id}" => expected)
      expect(saved.user_id).to eq(player.id)
    end

    it 'broadcasts a message without an id, so that browsers load the game again' do
      sent = broadcasts(message(owner).merge('id' => 1, 'meta' => meta), user: owner)

      saved = game.actions_dataset.first
      expected = message(owner).merge('user' => owner.id, 'created_at' => saved.created_at_ts, :_client_id => nil)
      expect(sent).to eq("/game/#{game.id}" => expected)
      expect(saved.action_id).to eq(1)
    end

    it 'returns the saved action with its saved time' do
      status, body = post_action(action.merge('created_at' => 5), user: owner)

      expect(status).to eq(200)
      saved = game.actions_dataset.first
      expect(body['action']).to include('id' => 1, 'created_at' => saved.created_at_ts)
    end

    it 'refuses an action without metadata' do
      expect_refusal(action.except('meta'), user: owner, status: 400, error: 'Game missing metadata')
    end

    it 'refuses an action that skips an id' do
      expect_refusal(action.merge('id' => 2), user: owner, status: 400, error: 'Game out of sync')
    end

    it 'refuses an action whose id is taken' do
      expect_success(action, user: owner)
      expect_refusal(action, user: player, status: 400, error: 'Game out of sync')
    end

    it 'accepts metadata from old versions, with player names and no manually_ended' do
      old = meta.merge('game_status' => 'finished', 'game_result' => { owner.name => 5, player.name => 4 },
                       'active_players' => [player.name])
      expect_success(action.merge('meta' => old), user: owner)

      expect(game.reload.acting.to_a).to eq([player.id])
      expect_finished(result: { owner.id.to_s => 5, player.id.to_s => 4 }, manually_ended: true)
    end

    {
      'user ids' => ->(user) { user.id.to_s },
      'player names' => :name.to_proc,
    }.each do |description, key|
      it "saves the result of a finished game by user id when it is sent by #{description}" do
        result = { key.call(owner) => 500, key.call(player) => 400 }
        finished = meta.merge('game_status' => 'finished', 'game_result' => result, 'manually_ended' => false)
        expect_success(action.merge('meta' => finished), user: owner)
        expect_finished(result: { owner.id.to_s => 500, player.id.to_s => 400 }, manually_ended: false)
      end
    end
  end
end
