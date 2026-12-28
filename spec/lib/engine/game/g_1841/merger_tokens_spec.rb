# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1841::Game do
  def place_map_token(game, corporation, hex_id)
    city = game.hex_by_id(hex_id).tile.cities.first
    token = Engine::Token.new(corporation, price: 0)
    corporation.tokens << token
    token.place(city)
    city.tokens[city.tokens.index(nil)] = token
  end

  def setup_merger(optional_rules, tokens_a:, tokens_b:, unplaced_b: 0)
    game = described_class.new(%w[a b c], optional_rules: optional_rules, seed: 123)
    player = game.players.first
    corpa = game.corporation_by_id('AFI')
    corpb = game.corporation_by_id('ATFA')
    target = game.corporation_by_id('CFCC')

    [corpa, corpb].each do |corporation|
      corporation.owner = player
      corporation.ipoed = true
      corporation.share_price = game.stock_market.market[0][0]
      corporation.instance_variable_set(:@floated, true)
    end
    target.owner = player

    corpa.tokens.clear
    corpb.tokens.clear
    tokens_a.each { |hex_id| place_map_token(game, corpa, hex_id) }
    tokens_b.each { |hex_id| place_map_token(game, corpb, hex_id) }
    unplaced_b.times { corpb.tokens << Engine::Token.new(corpb, price: 0) }

    game.instance_variable_set(:@round, game.operating_round(1))
    game.round.steps.each do |step|
      step.pass! unless step.is_a?(Engine::Game::G1841::Step::RemoveTokens)
    end
    [corpa, corpb, target].each { |corporation| corporation.instance_variable_set(:@floated, true) }

    game.instance_variable_set(:@merger_corpa, corpa)
    game.instance_variable_set(:@merger_corpb, corpb)
    game.instance_variable_set(:@merger_target, target)
    game.instance_variable_set(:@merger_tuscan, false)
    game.instance_variable_set(:@merger_decider, player)
    game.instance_variable_set(:@merger_dup_tokens, 0)
    game.send(:merger_tokens_finish)

    [game, target]
  end

  def remove_token(game, target, hex_id, corporation_id)
    city = game.hex_by_id(hex_id).tile.cities.first
    slot = city.tokens.index { |token| token&.corporation&.id == corporation_id }
    action = Engine::Action::RemoveToken.new(target, city: city, slot: slot)
    game.process_action(action, add_auto_actions: true)
    game.maybe_raise!
  end

  def pass(game, entity)
    game.process_action(Engine::Action::Pass.new(entity), add_auto_actions: true)
    game.maybe_raise!
  end

  def token_locations(corporation)
    corporation.tokens.map { |token| token.used ? token.city.hex.id : :unplaced }
  end

  def fixture_json(name)
    JSON.parse(File.read(File.join(FIXTURES_DIR, '1841', "#{name}.json")))
  end

  def fixture_prefix(data, id)
    data.merge('actions' => data['actions'].take_while { |action| action['id'] <= id })
  end

  def process(game, action)
    result = game.process_action(action, add_auto_actions: true)
    result.maybe_raise!
    result
  end

  def reload(base, game)
    data = base.merge('actions' => game.raw_actions.map(&:to_h))
    Engine::Game.load(data, strict: true).maybe_raise!
  end

  def owner_id(owner)
    return nil unless owner

    owner.respond_to?(:id) ? owner.id : owner.class.name
  end

  def game_snapshot(game)
    {
      round: game.round.class.name,
      step: game.round.active_step&.class&.name,
      entity: game.round.active_step&.current_entity&.id,
      active_entities: game.round.active_entities.map(&:id),
      corporations: game.corporations.map do |corporation|
        [corporation.id, corporation.cash,
         corporation.tokens.map { |t| t.used ? [t.city.hex.id, t.city.tokens.index(t)] : :unplaced },
         corporation.trains.map(&:name), corporation.share_price&.price, owner_id(corporation.owner)]
      end,
      players: game.players.map do |player|
        [player.id, player.cash, game.programmed_actions[player].map(&:type)]
      end,
      shares: game.corporations.flat_map(&:shares).uniq.map do |share|
        [share.id, share.percent, owner_id(share.owner)]
      end.sort,
    }
  end

  describe '132002' do
    it 'offers to remove tokens after the SFTC/SFTG merger' do
      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1841', '132002.json')))
      actions = data['actions']
      index = actions.index { |action| action['id'] == 534 }
      game = Engine::Game.load(data.merge('actions' => actions[0..index]), strict: true)
      merge_action = actions.find { |action| action['id'] == 535 }
      game.process_action(merge_action, add_auto_actions: true)
      game.maybe_raise!
      target = game.corporation_by_id('AFI')

      expect(game.round.active_step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
      expect(game.round.active_step.actions(target)).to contain_exactly('remove_token', 'pass')

      remove_token(game, target, 'F8', 'SFTC')
      pass(game, target)

      expect(token_locations(target)).to contain_exactly('M3', 'H4', 'J6', :unplaced)
    end
  end

  describe 'recording and reloading merger token actions' do
    let(:data) { fixture_json('132002') }
    let(:base) { fixture_prefix(data, 534) }
    let(:merge_action) { data['actions'].find { |action| action['id'] == 535 } }

    def start_game(base, merge_action)
      game = Engine::Game.load(base, strict: true).maybe_raise!
      process(game, merge_action)
    end

    it 'reloads a recorded removal with the same final state' do
      game = start_game(base, merge_action)
      target = game.corporation_by_id('AFI')
      remove_token(game, target, 'F8', 'SFTC')
      pass(game, target)
      reloaded = reload(base, game)

      expect(game_snapshot(reloaded)).to eq(game_snapshot(game))
      expect(token_locations(reloaded.corporation_by_id('AFI'))).to contain_exactly('M3', 'H4', 'J6', :unplaced)
    end

    it 'reloads a recorded decline with the same final state' do
      game = start_game(base, merge_action)
      target = game.corporation_by_id('AFI')
      pass(game, target)
      reloaded = reload(base, game)

      expect(game_snapshot(reloaded)).to eq(game_snapshot(game))
      expect(token_locations(reloaded.corporation_by_id('AFI'))).to contain_exactly('M3', 'H4', 'F8', 'J6', :unplaced)
    end

    it 'reloads program_share_pass and a message before the removal' do
      game = start_game(base, merge_action)
      target = game.corporation_by_id('AFI')
      player = game.players.first
      process(game, Engine::Action::ProgramSharePass.new(player))
      process(game, Engine::Action::Message.new(player, message: 'hi'))
      remove_token(game, target, 'F8', 'SFTC')
      pass(game, target)
      reloaded = reload(base, game)

      expect(game_snapshot(reloaded)).to eq(game_snapshot(game))
      expect(reloaded.programmed_actions[reloaded.players.first].map(&:type)).to eq(['program_share_pass'])
    end

    it 'reloads an undo and redo around a removal' do
      game = start_game(base, merge_action)
      target = game.corporation_by_id('AFI')
      player = game.players.first
      remove_token(game, target, 'F8', 'SFTC')
      game = process(game, Engine::Action::Undo.new(player))
      game = process(game, Engine::Action::Redo.new(player))
      target = game.corporation_by_id('AFI')
      pass(game, target)
      reloaded = reload(base, game)

      expect(game_snapshot(reloaded)).to eq(game_snapshot(game))
      expect(token_locations(reloaded.corporation_by_id('AFI'))).to contain_exactly('M3', 'H4', 'J6', :unplaced)
    end

    it 'reloads the Tuscan merger with a program_share_pass before the removal' do
      tuscan_base = fixture_prefix(data, 329)
      game = Engine::Game.load(tuscan_base, strict: true).maybe_raise!
      merge_action = data['actions'].find { |action| action['id'] == 330 }
      remove_action = data['actions'].find { |action| action['id'] == 331 }
      process(game, merge_action)
      expect(game.round.active_step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
      process(game, Engine::Action::ProgramSharePass.new(game.players.first))
      process(game, remove_action)
      reloaded = reload(tuscan_base, game)

      expect(game_snapshot(reloaded)).to eq(game_snapshot(game))
      expect(token_locations(reloaded.corporation_by_id('SFLi'))).to contain_exactly(
        'R14', 'Q11', :unplaced, :unplaced, :unplaced
      )
    end
  end

  describe 'discard_train after a merger' do
    it 'records and reloads the discard before the token choice' do
      data = fixture_json('1841_game_end_bankrupt')
      base = fixture_prefix(data, 495)
      game = Engine::Game.load(base, strict: true).maybe_raise!
      sftn = game.corporation_by_id('SFTN')
      process(game, Engine::Action::Merge.new(sftn, corporation: game.corporation_by_id('SFTG')))
      process(game, Engine::Action::Merge.new(sftn, corporation: game.corporation_by_id('CFCC')))
      step = game.round.active_step
      expect(step).to be_a(Engine::Step::DiscardTrain)
      entity = game.round.active_entities.first
      process(game, Engine::Action::DiscardTrain.new(entity, train: entity.trains.first))

      while game.round.active_step.is_a?(Engine::Game::G1841::Step::ChooseOption)
        step = game.round.active_step
        entity = step.current_entity
        choices = step.choices
        keys = choices.is_a?(Hash) ? choices.keys : choices
        choice = keys.map(&:to_s).include?('no') ? keys.find { |key| key.to_s == 'no' } : keys.first
        process(game, Engine::Action::Choose.new(entity, choice: choice))
      end

      expect(game.round.active_step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
      target = game.corporation_by_id('CFCC')
      pass(game, target)
      reloaded = reload(base, game)

      expect(game_snapshot(reloaded)).to eq(game_snapshot(game))
      expect(token_locations(reloaded.corporation_by_id('CFCC'))).to contain_exactly('H4', 'F8', 'J6', 'M3')
    end
  end

  describe 'Firenze OO tile' do
    it 'does not double count the token destroyed after the OO removal' do
      game = described_class.new(%w[a b c], seed: 123)
      player = game.players.first
      corpa = game.corporation_by_id('AFI')
      corpb = game.corporation_by_id('ATFA')
      target = game.corporation_by_id('CFCC')

      [corpa, corpb].each do |corporation|
        corporation.owner = player
        corporation.ipoed = true
        corporation.share_price = game.stock_market.market[0][0]
        corporation.instance_variable_set(:@floated, true)
      end
      target.owner = player
      pres_share = target.shares_of(target).find(&:president)
      game.share_pool.transfer_shares(pres_share.to_bundle, player, allow_president_change: true)

      corpa.tokens.clear
      corpb.tokens.clear
      place = lambda do |corporation, hex_id, city_index|
        city = game.hex_by_id(hex_id).tile.cities[city_index]
        token = Engine::Token.new(corporation, price: 0)
        corporation.tokens << token
        token.place(city)
        city.tokens[city.tokens.index(nil)] = token
      end
      place.call(corpa, 'R14', 0)
      place.call(corpa, 'K13', 0)
      place.call(corpb, 'R14', 1)
      place.call(corpb, 'J6', 0)

      game.instance_variable_set(:@round, game.operating_round(1))
      game.instance_variable_set(:@merger_corpa, corpa)
      game.instance_variable_set(:@merger_corpb, corpb)
      game.instance_variable_set(:@merger_target, target)
      game.instance_variable_set(:@merger_tuscan, false)
      game.instance_variable_set(:@merger_decider, player)
      game.send(:merger_tokens_start)

      step = game.round.active_step
      expect(step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
      expect(step.pending_oo).to be(true)
      expect(step.actions(target)).to contain_exactly('remove_token')

      game.round.steps.each do |round_step|
        round_step.pass! unless round_step.is_a?(Engine::Game::G1841::Step::RemoveTokens)
      end
      city = game.hex_by_id('R14').tile.cities.first
      slot = city.tokens.index { |token| token&.corporation == corpa }
      game.process_action(Engine::Action::RemoveToken.new(target, city: city, slot: slot), add_auto_actions: true)
      game.maybe_raise!

      step = game.round.active_step
      expect(step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
      expect(step.pending_oo).to be(false)
      pass(game, target)

      expect(token_locations(target)).to contain_exactly('R14', 'K13', 'J6')
    end
  end

  describe 'merger token messages' do
    def merger_token_messages(game)
      game.log.map(&:message).grep(/^(?:AFI and ATFA have |Remove |All old tokens are replaced by |CFCC keeps )/)
    end

    it 'explains an optional removal and that one token must stay on the board' do
      game, = setup_merger([], tokens_a: %w[K11 K13], tokens_b: %w[J6 H12], unplaced_b: 1)

      expect(merger_token_messages(game)).to eq(
        [
          'AFI and ATFA have 1 token on their charters. CFCC must keep at least 1 token on the board.',
          'Remove up to 3 AFI and/or ATFA tokens from the board, or pass to have them replaced by CFCC tokens.',
        ]
      )
    end

    it 'explains an optional removal when the old corporations have more than five tokens in total' do
      game, = setup_merger([], tokens_a: %w[K11 K13], tokens_b: %w[J6 H12], unplaced_b: 2)

      expect(merger_token_messages(game)).to eq(
        [
          'AFI and ATFA have 2 tokens on their charters. CFCC must keep at least 1 token on the board. ' \
          'CFCC can have at most 5 tokens.',
          'Remove up to 3 AFI and/or ATFA tokens from the board, or pass to have them replaced by CFCC tokens.',
        ]
      )
    end

    it 'uses singular token wording for one optional removal' do
      game, = setup_merger([], tokens_a: %w[K11], tokens_b: %w[J6], unplaced_b: 1)

      expect(merger_token_messages(game)).to eq(
        [
          'AFI and ATFA have 1 token on their charters. CFCC must keep at least 1 token on the board.',
          'Remove up to 1 AFI and/or ATFA token from the board, or pass to have it replaced by CFCC tokens.',
        ]
      )
    end

    it 'requires a range of removals when more than five tokens are on the board' do
      game, = setup_merger([], tokens_a: %w[K11 K13 K15], tokens_b: %w[L12 S11 H12])

      expect(merger_token_messages(game)).to eq(
        [
          'AFI and ATFA have no tokens on their charters. CFCC must keep at least 2 tokens on the board. ' \
          'CFCC can have at most 5 tokens.',
          'Remove 1 to 4 AFI and/or ATFA tokens from the board. The rest are replaced by CFCC tokens.',
        ]
      )
    end

    it 'explains what happens when there is nothing to choose' do
      game, target = setup_merger([], tokens_a: %w[K11], tokens_b: %w[J6])

      expect(merger_token_messages(game)).to eq(
        [
          'AFI and ATFA have no tokens on their charters. CFCC must keep at least 2 tokens on the board.',
          'All old tokens are replaced by CFCC tokens.',
        ]
      )
      expect(game.round.active_step).not_to be_a(Engine::Game::G1841::Step::RemoveTokens)
      expect(token_locations(target)).to contain_exactly('K11', 'J6')
    end
  end

  [[], [:version_1]].each do |optional_rules|
    version = optional_rules.include?(:version_1) ? '1' : '2'

    context "with 1841 version #{version} rules" do
      it 'offers to remove tokens after a merger that does not exceed the token limit' do
        game, target = setup_merger(optional_rules, tokens_a: %w[K11 K13], tokens_b: %w[J6 H12], unplaced_b: 1)
        step = game.round.active_step

        expect(step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
        expect(step.actions(target)).to contain_exactly('remove_token', 'pass')
        expect(step.pending_min).to eq(0)
        expect(step.pending_max).to eq(3)
      end

      it 'replaces the new corporation tokens when the player declines to remove any' do
        game, target = setup_merger(optional_rules, tokens_a: %w[K11 K13], tokens_b: %w[J6 H12], unplaced_b: 1)
        pass(game, target)

        expect(token_locations(target)).to contain_exactly('K11', 'K13', 'J6', 'H12', :unplaced)
      end

      it 'lets the player remove extra tokens so fewer tokens remain after the merger' do
        game, target = setup_merger(optional_rules, tokens_a: %w[K11 K13], tokens_b: %w[J6 H12], unplaced_b: 1)
        remove_token(game, target, 'J6', 'ATFA')

        expect(game.round.active_step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
        pass(game, target)

        expect(token_locations(target)).to contain_exactly('K11', 'K13', 'H12', :unplaced)
      end

      it 'does not move removed tokens to the new corporation charter' do
        game, target = setup_merger(optional_rules, tokens_a: %w[K11 K13], tokens_b: %w[J6 H12])
        remove_token(game, target, 'J6', 'ATFA')
        remove_token(game, target, 'H12', 'ATFA')

        expect(game.round.active_step).not_to be_a(Engine::Game::G1841::Step::RemoveTokens)
        expect(token_locations(target)).to contain_exactly('K11', 'K13')
      end

      it 'keeps the existing removal behavior when there are more than five old tokens' do
        game, target = setup_merger(optional_rules, tokens_a: %w[K11 K13 K15], tokens_b: %w[L12 S11 H12])
        step = game.round.active_step

        expect(step.actions(target)).not_to include('pass')
        expect(step.pending_min).to eq(1)
        expect(step.pending_max).to eq(4)

        remove_token(game, target, 'H12', 'ATFA')
        pass(game, target)

        expect(token_locations(target)).to contain_exactly('K11', 'K13', 'K15', 'L12', 'S11')
      end

      it 'allows removing tokens from a merger with more than five old tokens beyond the charter maximum' do
        game, target = setup_merger(optional_rules, tokens_a: %w[K11 K13 K15], tokens_b: %w[L12 S11], unplaced_b: 1)
        remove_token(game, target, 'S11', 'ATFA')
        remove_token(game, target, 'L12', 'ATFA')
        pass(game, target)

        expect(token_locations(target)).to contain_exactly('K11', 'K13', 'K15', :unplaced)
      end
    end
  end
end
