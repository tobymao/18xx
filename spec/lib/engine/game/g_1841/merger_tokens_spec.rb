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
    pres_share = target.shares_of(target).find(&:president)
    game.share_pool.transfer_shares(pres_share.to_bundle, player, allow_president_change: true)

    corpa.tokens.clear
    corpb.tokens.clear
    tokens_a.each { |hex_id| place_map_token(game, corpa, hex_id) }
    tokens_b.each { |hex_id| place_map_token(game, corpb, hex_id) }
    unplaced_b.times { corpb.tokens << Engine::Token.new(corpb, price: 0) }
    yield game if block_given?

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
    game.send(:merger_tokens_start)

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

  def help_text(game)
    Array(game.round.active_step&.help).reject(&:empty?)
  end

  def token_counts(corporation)
    board = corporation.tokens.count(&:used)
    [board, corporation.tokens.size - board]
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
      expect(help_text(game)).to eq(['AFI and ATFA both have a token in Firenze. Click the one to remove.'])
      expect(game.log.map(&:message)).to include('AFI and ATFA both have tokens in R14.')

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
      expect(help_text(game)).to eq(
        [
          'AFI has 1 token: 1 on the board and none on its charter.',
          'ATFA has 2 tokens: 2 on the board and none on its charter.',
          'CFCC has 3 tokens: 3 on the board and none on its charter.',
          'You can:',
          '- Click Pass to keep all 3.',
          '- Click a token on the map to remove it from the game.',
        ]
      )
      pass(game, target)

      expect(token_locations(target)).to contain_exactly('R14', 'K13', 'J6')
    end
  end

  describe 'merger token help' do
    let(:game_132002) do
      data = fixture_json('132002')
      game = Engine::Game.load(fixture_prefix(data, 534), strict: true).maybe_raise!
      process(game, data['actions'].find { |action| action['id'] == 535 })
    end
    let(:help_132002) do
      [
        'Both had a token in Torino, so one was removed.',
        'SFTC has 3 tokens: 3 on the board and none on its charter.',
        'SFTG has 2 tokens: 1 on the board and 1 on its charter.',
        'AFI has 5 tokens: 4 on the board and 1 on its charter.',
        'You can:',
        '- Click Pass to keep all 5.',
        '- Click a token on the map to remove it from the game.',
      ]
    end

    it 'shows each corporation and the choices, and keeps what Pass says' do
      game = game_132002
      expect(help_text(game)).to eq(help_132002)

      target = game.corporation_by_id('AFI')
      pass(game, target)

      expect(token_counts(target)).to eq([4, 1])
      expect(game.log.map(&:message)).to include('AFI has 5 tokens')
    end

    it 'recounts after a token is given up and after an undo' do
      game = game_132002
      target = game.corporation_by_id('AFI')
      remove_token(game, target, 'F8', 'SFTC')

      expect(help_text(game)).to eq(
        [
          'Both had a token in Torino, so one was removed.',
          'SFTC has 2 tokens: 2 on the board and none on its charter.',
          'SFTG has 2 tokens: 1 on the board and 1 on its charter.',
          'AFI has 4 tokens: 3 on the board and 1 on its charter.',
          'You can:',
          '- Click Pass to keep all 4.',
          '- Click a token on the map to remove it from the game.',
        ]
      )

      game = process(game, Engine::Action::Undo.new(game.players.first))

      expect(help_text(game)).to eq(help_132002)
    end

    it 'counts each corporation when there is no duplicate' do
      game, = setup_merger([], tokens_a: %w[K11 K13], tokens_b: %w[J6 H12], unplaced_b: 1)

      expect(help_text(game)).to eq(
        [
          'AFI has 2 tokens: 2 on the board and none on its charter.',
          'ATFA has 3 tokens: 2 on the board and 1 on its charter.',
          'CFCC has 5 tokens: 4 on the board and 1 on its charter.',
          'You can:',
          '- Click Pass to keep all 5.',
          '- Click a token on the map to remove it from the game.',
        ]
      )
    end

    it 'offers to keep a charter token instead when there are more than five tokens' do
      game, target = setup_merger([], tokens_a: %w[K11 K13 K15], tokens_b: %w[J6 H12], unplaced_b: 2)

      expect(help_text(game)).to eq(
        [
          'AFI has 3 tokens: 3 on the board and none on its charter.',
          'ATFA has 4 tokens: 2 on the board and 2 on its charter.',
          'CFCC has 7 tokens, but can keep only 5: 5 on the board and 2 on its charter.',
          'You can:',
          '- Click Pass to keep the 5 on the board.',
          '- Click a token on the map to remove it from the game and keep one from the charter instead.',
        ]
      )

      remove_token(game, target, 'H12', 'ATFA')

      expect(help_text(game)[2..]).to eq(
        [
          'CFCC has 6 tokens, but can keep only 5: 4 on the board and 2 on its charter.',
          'You can:',
          '- Click Pass to keep the 4 on the board and 1 from the charter.',
          '- Click a token on the map to remove it from the game and keep one from the charter instead.',
        ]
      )

      pass(game, target)

      expect(token_counts(target)).to eq([4, 1])
      expect(game.log.map(&:message)).to include('CFCC has 5 tokens')
    end

    it 'only asks to give up a token when there are too many on the board' do
      game, target = setup_merger([], tokens_a: %w[K11 K13 K15], tokens_b: %w[L12 S11 H12])

      expect(help_text(game)).to eq(
        [
          'AFI has 3 tokens: 3 on the board and none on its charter.',
          'ATFA has 3 tokens: 3 on the board and none on its charter.',
          'CFCC has 6 tokens, but can keep only 5: 6 on the board and none on its charter.',
          'Click at least 1 token on the map to remove it from the game.',
        ]
      )

      remove_token(game, target, 'H12', 'ATFA')

      expect(help_text(game)[2..]).to eq(
        [
          'CFCC has 5 tokens: 5 on the board and none on its charter.',
          'You can:',
          '- Click Pass to keep all 5.',
          '- Click a token on the map to remove it from the game.',
        ]
      )
      pass(game, target)

      expect(token_counts(target)).to eq([5, 0])
    end

    it 'counts the tokens still to give up' do
      game, = setup_merger([], tokens_a: %w[K11 K13 K15 D16], tokens_b: %w[L12 S11 H12])

      expect(help_text(game).last).to eq('Click at least 2 tokens on the map to remove them from the game.')
    end

    it 'names the city where a duplicate was removed and leaves it out of the counts' do
      game, target = setup_merger([], tokens_a: %w[K11 K13], tokens_b: %w[H12], unplaced_b: 1) do |new_game|
        new_game.hex_by_id('J6').lay(new_game.tile_by_id('14-0'))
        %w[AFI ATFA].each { |id| place_map_token(new_game, new_game.corporation_by_id(id), 'J6') }
      end

      expect(help_text(game)).to eq(
        [
          'Both had a token in Alessandria, so one was removed.',
          'AFI has 3 tokens: 3 on the board and none on its charter.',
          'ATFA has 2 tokens: 1 on the board and 1 on its charter.',
          'CFCC has 5 tokens: 4 on the board and 1 on its charter.',
          'You can:',
          '- Click Pass to keep all 5.',
          '- Click a token on the map to remove it from the game.',
        ]
      )

      pass(game, target)

      expect(token_counts(target)).to eq([4, 1])
    end

    it 'shows nothing once no further token may be given up' do
      game, target = setup_merger([], tokens_a: %w[K11 K13], tokens_b: %w[J6])
      remove_token(game, target, 'J6', 'ATFA')

      expect(game.round.active_step).not_to be_a(Engine::Game::G1841::Step::RemoveTokens)
      expect(help_text(game)).to eq([])
      expect(token_counts(target)).to eq([2, 0])
    end

    it 'has no choice to explain when the total is raised to two' do
      game, target = setup_merger([], tokens_a: [], tokens_b: []) do |new_game|
        new_game.hex_by_id('J6').lay(new_game.tile_by_id('14-0'))
        %w[AFI ATFA].each { |id| place_map_token(new_game, new_game.corporation_by_id(id), 'J6') }
      end

      expect(help_text(game)).to eq([])
      expect(token_counts(target)).to eq([1, 1])
      expect(game.log.map(&:message)).to include('CFCC has 2 tokens')
    end

    it 'has no help in the Tuscan merger' do
      data = fixture_json('132002')
      game = Engine::Game.load(fixture_prefix(data, 329), strict: true).maybe_raise!
      process(game, data['actions'].find { |action| action['id'] == 330 })

      expect(game.round.active_step).to be_a(Engine::Game::G1841::Step::RemoveTokens)
      expect(help_text(game)).to eq([])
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

  describe 'Ferdinandea Secession token purchases' do
    it 'does not offer additional tokens to a frozen successor corporation' do
      data = fixture_json('132002')
      game = Engine::Game.load(fixture_prefix(data, 325), strict: true).maybe_raise!
      irsff = game.corporation_by_id('IRSFF')
      irsff.instance_variable_set(:@cash, 1000)
      old_owner = irsff.owner
      ordinary_shares = game.players.flat_map { |player| player.shares_of(irsff) }.reject(&:president)
      recipients = (game.players - [old_owner]) + [game.share_pool]
      ordinary_shares.zip(recipients).each { |share, owner| game.transfer_share(share, owner) }
      process(game, data['actions'].find { |action| action['id'] == 326 })

      loop do
        step = game.round.active_step
        break if step.is_a?(Engine::Game::G1841::Step::BuyNewTokens)

        choice = { pick_exchange_pres: :a, pick_exchange_corp: :a, offer_again: :n, share_offer: :no }.fetch(step.pending_type)
        process(game, Engine::Action::Choose.new(step.current_entity, choice: choice))
      end

      step = game.round.active_step
      expect(step.pending_corp).to eq(game.corporation_by_id('SB'))
      process(game, Engine::Action::Choose.new(step.pending_entity, choice: 0))

      expect(game.log.map(&:message)).to include('SFL is frozen and cannot buy additional tokens')
      expect(game.round.buy_tokens).to be_empty
      expect(game.round.active_step).not_to be_a(Engine::Game::G1841::Step::BuyNewTokens)
      expect(game.frozen?(game.corporation_by_id('SFL'))).to be(true)
    end
  end

  describe 'Ferdinandea Secession with a frozen IRSFF' do
    [
      [0, { 'IRSFF' => [], 'SB' => [20], 'SFL' => [20] }],
      [3, { 'IRSFF' => [], 'SB' => [20], 'SFL' => [20, 10] }],
    ].each do |pool_shares, holdings|
      it "exchanges the president's share and #{pool_shares} other shares in the share pool" do
        data = fixture_json('132002')
        game = Engine::Game.load(fixture_prefix(data, 325), strict: true).maybe_raise!
        irsff = game.corporation_by_id('IRSFF')
        president_share, *ordinary_shares = game.players.flat_map { |player| player.shares_of(irsff) }.sort_by(&:index)
        recipients = Array.new(pool_shares, game.share_pool) + game.players
        ordinary_shares.zip(recipients).each { |share, owner| game.transfer_share(share, owner) }
        game.transfer_share(president_share, game.share_pool)
        irsff.owner = game.share_pool

        process(game, data['actions'].find { |action| action['id'] == 326 })
        while (step = game.round.active_step).pending_type == :pick_exchange_corp
          process(game, Engine::Action::Choose.new(step.current_entity, choice: :b))
        end

        expect(holdings.to_h { |id, _| [id, game.share_pool.shares_of(game.corporation_by_id(id)).map(&:percent)] })
          .to eq(holdings)
        expect(%w[SB SFL].map { |id| game.corporation_by_id(id).owner }).to all(eq(game.share_pool))
      end
    end
  end
end
