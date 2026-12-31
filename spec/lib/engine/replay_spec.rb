# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Replay do
    def fixture(name)
      JSON.parse(File.read("#{FIXTURES_DIR}/#{name}.json"))
    end

    def play(game, *actions)
      actions.reduce(game) { |played, action| played.process_action(action, add_auto_actions: true).maybe_raise! }
    end

    def undo(game, action_id: nil)
      play(game, { 'type' => 'undo', 'entity' => 344, 'entity_type' => 'player', 'user' => 90, 'action_id' => action_id }.compact)
    end

    def moves(game)
      described_class.new(game).moves
    end

    def state(game)
      {
        log: game.log.map { |entry| entry.message.is_a?(String) ? entry.message : entry.message.message },
        entity: game.round.current_entity.name,
        cash: (game.players + game.corporations).map(&:cash),
        shares: game.shares.map { |share| [share.id, share.owner.name] }.sort,
        trains: game.trains.map { |train| [train.id, train.owner&.name] },
        prices: game.corporations.map { |corporation| corporation.share_price&.price },
        tiles: game.hexes.map { |hex| [hex.id, hex.tile.id, hex.tile.rotation] },
      }
    end

    let(:data) { fixture('1889/314') }
    let(:original) { data['actions'].to_h { |action| [action['id'], action] } }
    let(:extra_train) { original[25].merge('train' => '2-2') }

    def game_at(action_id)
      Game.load(data, at_action: action_id)
    end

    def buy_extra_train(game)
      play(game, extra_train, original[26])
    end

    it 'has nothing to replay before a new move is made' do
      expect(moves(undo(game_at(46), action_id: 25))).to be_empty
    end

    it 'has nothing to replay after a redo' do
      game = play(undo(game_at(45), action_id: 25), original[45].merge('type' => 'redo'))

      expect(moves(play(game, original[46]))).to be_empty
    end

    it 'lets the next company buy another copy of the same train' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      actions = described_class.new(game).actions
      replayed = play(game, *actions)

      expect(actions.size).to eq(21)
      expect(replayed.corporation_by_id('SR').trains.map(&:id)).to eq(%w[2-3 2-4])
      expect(replayed.corporation_by_id('SR').cash).to eq(game_at(46).corporation_by_id('SR').cash)
    end

    it 'lets a later turn use another copy of the same tile' do
      game = play(undo(game_at(48), action_id: 21), original[22].merge('tile' => '8-1'))

      expect(moves(game).size).to eq(26)
    end

    it 'lets a later turn use another copy of the same share' do
      game = play(undo(game_at(46), action_id: 9), original[10].merge('shares' => ['KO_2']))

      expect(moves(game).size).to eq(36)
    end

    it 'keeps the moves from before several undos in a row' do
      game = undo(undo(undo(game_at(46)), action_id: 40), action_id: 25)

      expect(moves(buy_extra_train(game)).size).to eq(20)
    end

    it 'keeps the old moves when the new turn itself is partly undone' do
      game = undo(play(undo(game_at(46), action_id: 25), extra_train))

      expect(moves(play(game, original[26])).size).to eq(20)
    end

    it 'leaves out moves that had already been undone' do
      game = play(undo(game_at(46)), original[46])
      game = undo(game, action_id: 25)

      expect(moves(buy_extra_train(game)).size).to eq(20)
    end

    it 'uses the moves from just before the undo, not an older abandoned line' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      game = play(game, *(27..40).map { |id| original[id] })
      game = undo(game, action_id: game.current_action_id - 15)

      expect(moves(play(game, original[26])).size).to eq(14)
    end

    it 'still offers a single later move when the turn has more moves than before' do
      game = play(undo(game_at(27), action_id: 23), *original.values_at(24, 25), extra_train)
      game = play(game, extra_train.merge('train' => '2-3'))

      expect(moves(game).map { |move| move['type'] }).to eq(['par'])
    end

    it 'does not offer the same moves again once they are replayed or entered by hand' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      replayed = play(game.clone(game.raw_actions), *described_class.new(game).actions)
      by_hand = play(game, *(27..43).map { |id| original[id] }, original[44].merge('train' => '2-3'))

      expect(moves(replayed)).to be_empty
      expect(moves(by_hand).map { |move| move['type'] }).to eq(%w[buy_train pass])
    end

    it 'replays without the log line of an earlier replay, and with the train that is on top now' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      game = undo(play(game, *described_class.new(game).actions), action_id: 25)

      expect(moves(play(game, original[26])).map { |move| move['type'] }.tally).to eq(
        'par' => 1, 'pass' => 13, 'buy_shares' => 3, 'lay_tile' => 1, 'buy_train' => 2
      )
    end

    it 'can undo and replay again inside the replayed moves' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      game = play(game, *described_class.new(game).actions)
      game = undo(game, action_id: game.current_action_id - 4)
      game = play(game, original[43].merge('rotation' => 5))

      expect(moves(game).map { |move| move['type'] }).to eq(%w[buy_train buy_train pass])
    end

    it 'keeps a program another player turned on during the changed turn' do
      program = original[54].merge('type' => 'program_share_pass', 'entity' => 344)
      game = play(game_at(53), program, *original.values_at(54, 55, 56))
      game = play(undo(game, action_id: 52), original[54])

      expect(moves(game).map { |move| move['type'] }).to eq(%w[program_share_pass sell_shares par])
      expect(moves(game).last['auto_actions'].map { |action| action['entity'] }).to eq([344])
    end

    it 'drops the pass of a program that no longer ends its player\'s turn' do
      game = Game.load(fixture('18RoyalGorge/18RoyalGorge_game_end_bankrupt'), at_action: 333)
      game = play(undo(game, action_id: 330), { 'type' => 'pass', 'entity' => 14_294, 'entity_type' => 'player' })

      expect(moves(game).map { |move| move.slice('type', 'auto_actions') }).to eq(
        [{ 'type' => 'program_share_pass' }, { 'type' => 'pass' }]
      )
    end

    it 'offers nothing when a route is now worth something else' do
      game = Game.load(fixture('1830/1830_game_end_bank'), at_action: 174)
      game = play(undo(game, action_id: 171), original[23].merge('entity' => 'B&O'))

      expect(moves(game)).to be_empty
    end

    it 'offers nothing when a later sale would pay another price' do
      sale = original[53].merge('type' => 'sell_shares', 'shares' => ['KO_1'], 'percent' => 10)
      game = play(undo(game_at(56), action_id: 52), sale, original[54])

      expect(moves(game)).to be_empty
    end

    it 'offers nothing when a company would buy back its share at another price' do
      game = Game.load(fixture('18LosAngeles1/hs_srwgrtvq_1602711223'), at_action: 186)
      dividend = game.raw_actions.find { |action| action['id'] == 163 }
      game = play(undo(game, action_id: 162), dividend.merge('kind' => 'withhold'))

      expect(moves(game)).to be_empty
    end

    it 'offers nothing when a later token would have another cost' do
      game = Game.load(fixture('1858/1858-quick-start-a'), at_action: 1026)
      token = game.raw_actions.find { |action| action['id'] == 905 }
      game = play(undo(game, action_id: 904), token.merge('city' => '707-0-0', 'slot' => 0, 'cost' => 80))

      expect(moves(game)).to be_empty
    end

    it 'offers nothing when another player now runs a later company' do
      sale = original[53].merge('type' => 'sell_shares', 'shares' => %w[KO_3 KO_6], 'percent' => 20)
      game = play(undo(game_at(48), action_id: 27), sale, original[28])

      expect(game.corporation_by_id('KO').owner.id).to eq(90)
      expect(moves(game)).to be_empty
    end

    it 'offers nothing when a later share purchase would now pay the company too' do
      game = Game.load(fixture('1856/move_up_price_sr1'), at_action: 11)
      game = play(undo(game, action_id: 9), { 'type' => 'pass', 'entity' => 3, 'entity_type' => 'player' })

      expect(moves(game)).to be_empty
    end

    it 'offers nothing when a pass would no longer end the turn' do
      expect(moves(Game.load(fixture('1817NA/25351'), at_action: 842))).to be_empty
    end

    {
      '1817NA/25351' => [846, 24],
      '1822/33845' => [1347, 0],
    }.each do |name, (action_id, count)|
      it "offers #{count} moves in #{name} at action #{action_id}" do
        expect(moves(Game.load(fixture(name), at_action: action_id)).size).to eq(count)
      end
    end

    it 'gives the same state when the replayed moves are saved and loaded' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      actions = JSON.parse(described_class.new(game).actions.to_json)
      saved = data.merge('actions' => game.raw_actions + actions)
      played = actions.reduce(game) { |g, action| g.process_action(action, validate_auto_actions: true).maybe_raise! }

      expect(state(Game.load(saved, strict: true).maybe_raise!)).to eq(state(played))
    end

    it 'logs who undid, what changed, who replayed and how many moves' do
      game = buy_extra_train(undo(game_at(46), action_id: 25))
      log = described_class.new(game).actions(replayed_by: 639).first

      expect(log['entity']).to eq(90)
      expect(log['message']).to eq(
        'undid moves and changed what KO did. Now: KO buys a 2 train for ¥80 from The Depot. '\
        'Player 1 replayed the 20 moves that followed.'
      )
    end

    it 'leaves master mode out of what changed' do
      game = play(undo(game_at(46), action_id: 25), extra_train.merge('user' => 90), original[26].merge('user' => 90))

      expect(described_class.new(game).actions.first['message']).to include('Now: KO buys a 2 train for ¥80 from The Depot. P')
    end
  end
end
