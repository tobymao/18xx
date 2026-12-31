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

    def without_auto_action_times(action)
      return action unless action['auto_actions']

      action.merge('auto_actions' => action['auto_actions'].map { |auto_action| auto_action.except('created_at') })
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
          expect_success({ 'type' => 'undo', 'entity' => owner.id, 'entity_type' => 'player' }, user: owner)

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
  end

  context 'with a blind auction' do
    let(:owner) { create_user('auction_owner') }
    let(:players) { [owner, create_user('auction_second'), create_user('auction_third')] }
    let(:game) do
      create_game(owner, players: players, title: '1841', status: 'active',
                         settings: { optional_rules: ['version_1'], player_order: players.map(&:id) })
    end
    let(:bids) do
      remaining = Array.new(Engine::Game.load(game).companies.size - 1, 0)
      [20, 30, 40].zip(players).map do |amount, player|
        { 'type' => 'blind_bid', 'entity' => player.id, 'entity_type' => 'player', 'bids' => [amount, *remaining] }
      end
    end

    let(:undo) { { 'type' => 'undo', 'entity' => owner.id, 'entity_type' => 'player' } }

    def visible_bids
      game.reload.actions_h(include_actions: true).filter_map { |action| action['bids'] }
    end

    it 'masks bids until the last player bids and prevents undoing the reveal' do
      sent = broadcasts(bids.first, user: owner)
      expect(sent["/game/#{game.id}"]).to eq(id: 1, refresh: true, _client_id: nil)
      status, pending = post_action(bids[1], user: players[1])
      expect(status).to eq(200)
      hidden = Array.new(bids.first['bids'].size, 0)
      expect(pending['actions'].map { |a| a['bids'] }).to eq([hidden, hidden])
      expect(game.reload.actions_h(include_actions: true)).to eq(pending['actions'])

      status, closed = post_action(bids.last, user: players.last)
      expect(status).to eq(200)
      expect(closed['actions'].map { |a| a['bids'] }).to eq(bids.map { |a| a['bids'] })
      expect(closed['actions'].last).to include('reveals' => true)
      expect(closed['actions'].last).not_to have_key('sealed')
      expect(game.reload.actions_h(include_actions: true)).to eq(closed['actions'])
      expect_refusal(undo, user: owner, status: 400, error: /revealed auction/)

      current = players.find { |player| player.id == game.reload.acting.first }
      expect_success({ 'type' => 'pass', 'entity' => current.id, 'entity_type' => 'player' }, user: current)
      expect_refusal(undo.merge('action_id' => 0), user: owner, status: 400, error: /revealed auction/)
      expect_success(undo, user: owner)
    end

    it 'reveals the bids that counted even if previous actions are removed and the bids are renumbered' do
      expect_success(message(owner), user: owner)
      expect_success(bids.first, user: owner)
      expect_success(undo, user: owner)
      bids.zip(players) { |bid, player| expect_success(bid, user: player) }
      amounts = bids.map { |bid| bid['bids'] }
      expected = [Array.new(amounts.first.size, 0), *amounts]
      expect(visible_bids).to eq(expected)

      game.actions_dataset.where(action_id: 1).delete
      game.actions_dataset.order(:action_id).select_map(:action_id).each do |id|
        game.actions_dataset.where(action_id: id).update(action_id: id - 1)
      end

      expect(visible_bids).to eq(expected)
    end

    it 'lets a participant submit a blind bid for an absent player in master mode' do
      expect_success(bids.first, user: owner)
      expect_success(bids[1], user: owner)

      expect(game.actions_dataset.last.to_h).to include('user' => owner.id, 'entity' => players[1].id)
      expect(visible_bids.last).to eq(Array.new(bids[1]['bids'].size, 0))
    end

    it 'exposes the earlier bids and accepts the usual client metadata when an auction is pinned' do
      expect_success(bids.first, user: owner)
      expect(visible_bids.first).to eq(Array.new(bids.first['bids'].size, 0))

      game.update(settings: game.settings.merge('pin' => 'abc123'))
      expect(visible_bids.first).to eq(bids.first['bids'])
      meta = {
        'game_result' => {},
        'game_status' => 'active',
        'active_players' => [players.last.id],
        'turn' => 1,
        'round' => 'Auction Round',
      }
      sent = broadcasts(bids[1].merge('id' => 2, 'meta' => meta), user: players[1])
      expect(sent["/game/#{game.id}"]).to include('bids' => bids[1]['bids'], 'id' => 2)
      expect(visible_bids).to eq(bids.take(2).map { |bid| bid['bids'] })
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
