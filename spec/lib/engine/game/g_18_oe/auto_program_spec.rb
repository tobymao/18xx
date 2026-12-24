# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE auto programs and stock round choices' do
  include G18OESpecHelpers

  def enable_auto_pass!(game, player)
    act!(game, Engine::Action::ProgramSharePass.new(player))
  end

  def pass_with_auto_actions!(game, entity)
    pass = Engine::Action::Pass.new(entity)
    game.process_action(pass, add_auto_actions: true)
    raise "#{pass.class}: #{game.exception}" if game.exception

    pass.auto_actions
  end

  context 'reserving a regional share' do
    let(:game) { new_game }
    let!(:round) { enter_round!(game, game.stock_round) }
    let(:president) { game.players[1] }
    let(:watcher) { game.players[2] }
    let!(:regional) { start_regional!(game, 'LNWR', president) }

    before do
      enable_auto_pass!(game, watcher)
      act!(game, Engine::Action::Pass.new(game.round.current_entity)) until game.round.current_entity == president
    end

    it 'disables another player\'s auto pass when the president reserves on their turn' do
      last_to_act = round.last_to_act
      priority = game.send(:priority_deal_player)

      act!(game, Engine::Action::Choose.new(president, choice: 'reserve', target: regional))

      expect(round.current_actions).to be_empty
      expect(round.last_to_act).to eq(last_to_act)
      expect(game.send(:priority_deal_player)).to eq(priority)
      expect(round.current_entity).to eq(president)

      actions = pass_with_auto_actions!(game, president)
      disable = actions.find { |action| action.is_a?(Engine::Action::ProgramDisable) }

      expect(disable).not_to be_nil
      expect(disable.entity).to eq(watcher)
      expect(disable.reason).to eq('Unknown action choose disabling for safety')
      expect(game.programmed_actions[watcher]).to be_empty
    end
  end

  context 'reserving a regional share in response to a buy' do
    let(:game) { new_game }
    let!(:round) { enter_round!(game, game.stock_round) }
    let(:buyer) { game.players[0] }
    let(:president) { game.players[1] }
    let!(:regional) { start_regional!(game, 'LNWR', president) }

    before do
      allow(game).to receive(:major_phase?).and_return(true)
      game.players.each { |player| fund!(game, player) }
      enable_auto_pass!(game, buyer)
      act!(game, Engine::Action::Pass.new(game.round.current_entity)) until game.round.current_entity == buyer
    end

    it 'disables the buyer\'s auto pass when the president reserves the share' do
      share = regional.ipo_shares.reject(&:president).first
      act!(game, Engine::Action::BuyShares.new(buyer, shares: [share], percent: share.percent))
      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::ReserveShare)

      choose = Engine::Action::Choose.new(president, choice: 'reserve')
      game.process_action(choose, add_auto_actions: true)
      raise "#{choose.class}: #{game.exception}" if game.exception

      disable = choose.auto_actions.find { |action| action.is_a?(Engine::Action::ProgramDisable) }

      expect(disable).not_to be_nil
      expect(disable.entity).to eq(buyer)
      expect(disable.reason).to eq('Unknown action choose disabling for safety')
      expect(game.programmed_actions[buyer]).to be_empty
    end
  end

  context 'using BBBT' do
    let(:game) { new_game }
    let(:round) { stock_round!(game) }
    let(:owner) { round.current_entity }
    let(:watcher) { round.entities[(round.entities.index(owner) + 1) % round.entities.size] }
    let(:bbbt) { give_company!(owner, game.company_by_id('BBBT')) }
    let!(:regional) { start_regional!(game, 'LNWR', owner) }

    before do
      bbbt
      enable_auto_pass!(game, watcher)
    end

    it 'disables another player\'s auto pass when BBBT reserves a share' do
      act!(game, Engine::Action::Choose.new(owner, choice: 'bbbt_custody', target: bbbt))
      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTAbility)
      act!(game, Engine::Action::Choose.new(owner, choice: 'custody', target: regional))

      actions = pass_with_auto_actions!(game, owner)
      disable = actions.find { |action| action.is_a?(Engine::Action::ProgramDisable) }

      expect(disable).not_to be_nil
      expect(disable.entity).to eq(watcher)
      expect(disable.reason).to eq('Unknown action choose disabling for safety')
      expect(game.programmed_actions[watcher]).to be_empty
    end

    it 'does not disable another player\'s auto pass when a BBBT use is started and cancelled' do
      act!(game, Engine::Action::Choose.new(owner, choice: 'bbbt_repar', target: bbbt))
      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTAbility)
      act!(game, Engine::Action::Pass.new(owner))
      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BuySellParShares)

      actions = pass_with_auto_actions!(game, owner)

      expect(actions.map(&:class)).to eq([Engine::Action::Pass])
      expect(actions.first.entity).to eq(watcher)
      expect(game.programmed_actions[watcher].size).to eq(1)
    end

    it 'does not disable another player\'s auto pass when a private is flipped face down' do
      company = give_company!(owner, game.company_by_id('WCF'))
      act!(game, Engine::Action::Choose.new(owner, choice: 'flip_private', target: company))

      actions = pass_with_auto_actions!(game, owner)

      expect(actions.map(&:class)).to eq([Engine::Action::Pass])
      expect(game.programmed_actions[watcher].size).to eq(1)
    end

    it 'does not disable another player\'s auto pass when a private is removed' do
      company = give_company!(owner, game.company_by_id('WCF'))
      act!(game, Engine::Action::Choose.new(owner, choice: 'remove_private', target: company))

      actions = pass_with_auto_actions!(game, owner)

      expect(actions.map(&:class)).to eq([Engine::Action::Pass])
      expect(game.programmed_actions[watcher].size).to eq(1)
    end

    it 'disables another player\'s auto pass when BBBT reserves a share in response to their buy' do
      allow(game).to receive(:major_phase?).and_return(true)
      fund!(game, watcher)
      act!(game, Engine::Action::Pass.new(owner))
      expect(round.current_entity).to eq(watcher)
      bundle = Engine::ShareBundle.new(regional.treasury_shares)
      act!(game, Engine::Action::BuyShares.new(watcher, shares: bundle.shares, percent: 50))
      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTResponse)

      choose = Engine::Action::Choose.new(owner, choice: 'reserve')
      game.process_action(choose, add_auto_actions: true)
      raise "#{choose.class}: #{game.exception}" if game.exception

      disable = choose.auto_actions.find { |action| action.is_a?(Engine::Action::ProgramDisable) }

      expect(disable).not_to be_nil
      expect(disable.entity).to eq(watcher)
      expect(game.programmed_actions[watcher]).to be_empty
    end
  end

  context 'reloading and undoing a program disable' do
    it 'reloads and undoes a game with the program disable action' do
      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '18OE/full_game_7p.json')))
      actions = data['actions'].select { |action| action['id'] <= 994 }
      base = data.merge('actions' => actions)
      game = Engine::Game.load(base)
      owner = game.round.current_entity
      watcher = game.players.find { |player| player.id == 7 }

      program = Engine::Action::ProgramSharePass.new(watcher)
      game.process_action(program)
      start = Engine::Action::Choose.new(owner, choice: 'bbbt_custody', target: game.company_by_id('BBBT'))
      game.process_action(start)
      use = Engine::Action::Choose.new(owner, choice: 'custody', target: game.corporation_by_id('MKV'))
      game.process_action(use)
      pass = Engine::Action::Pass.new(owner)
      game.process_action(pass, add_auto_actions: true)
      raise "#{pass.class}: #{game.exception}" if game.exception

      expect(pass.auto_actions.map(&:class)).to eq([Engine::Action::ProgramDisable])
      expect(game.programmed_actions[watcher]).to be_empty

      reload_data = base.merge('actions' => actions + [program.to_h, start.to_h, use.to_h, pass.to_h])
      reloaded = Engine::Game.load(reload_data)
      raise reloaded.exception if reloaded.exception

      reloaded_watcher = reloaded.players.find { |player| player.id == 7 }
      expect(reloaded.programmed_actions[reloaded_watcher]).to be_empty
      expect(reloaded.round.current_entity.id).to eq(7)

      undone = reloaded.process_action(Engine::Action::Undo.new(reloaded.round.current_entity))
      raise undone.exception if undone.exception

      undone_watcher = undone.players.find { |player| player.id == 7 }
      expect(undone.programmed_actions[undone_watcher].size).to eq(1)
      expect(undone.round.current_entity.id).to eq(6)
    end
  end
end
