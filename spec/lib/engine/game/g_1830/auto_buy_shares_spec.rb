# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1830::Game do
    def enable_program(game, player, corporation, until_condition:, from_market: false, auto_pass_after: true)
      program = Action::ProgramBuyShares.new(
        player,
        corporation: corporation,
        until_condition: until_condition,
        from_market: from_market,
        auto_pass_after: auto_pass_after
      )
      game.process_action(program, add_auto_actions: true).maybe_raise!
      program
    end

    def pass_until_auto_for(game, player)
      20.times do
        action = Action::Pass.new(game.current_entity)
        game.process_action(action, add_auto_actions: true).maybe_raise!
        return action if action.auto_actions.any? { |a| a.entity == player }
      end
      raise 'no automatic actions for player'
    end

    def actions_for(actions, player)
      actions.select { |a| a.entity == player }
    end

    context '29133' do
      it 'auto-passes after the program reaches its target' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        nyc = game.corporation_by_id('NYC')
        program = enable_program(game, player, nyc, until_condition: 1)

        expect(program.auto_actions.map(&:type)).to eq(%w[buy_shares program_disable program_share_pass pass])
        expect(player.num_shares_of(nyc)).to eq(1)
        expect(game.programmed_actions[player].map(&:class)).to eq([Action::ProgramSharePass])
        expect(game.current_entity).not_to eq(player)
      end

      it 'does not auto-pass when the goal was already met when the program was set' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        prr = game.corporation_by_id('PRR')
        expect(prr.floated?).to be(true)

        program = enable_program(game, player, prr, until_condition: 'float')

        expect(program.auto_actions.map(&:type)).to eq(['program_disable'])
        expect(program.auto_actions.first.reason).to eq('PRR is floated')
        expect(game.programmed_actions[player]).to be_empty
        expect(game.current_entity).to eq(player)
      end

      it 'auto-passes when the goal is met by the program purchase on an earlier turn (1 share)' do
        game = fixture_at_action(23, clear_cache: true)
        player = game.current_entity
        corp = game.corporation_by_id('B&O')
        program = enable_program(game, player, corp, until_condition: 1)

        expect(program.auto_actions.map(&:type)).to eq(['buy_shares'])
        expect(player.num_shares_of(corp)).to eq(1)
        expect(game.programmed_actions[player]).to eq([program])

        trigger = pass_until_auto_for(game, player)
        target_actions = actions_for(trigger.auto_actions, player)
        expect(target_actions.map(&:type)).to eq(%w[program_disable program_share_pass pass])
        expect(target_actions.first.reason).to eq('1 share(s) bought in B&O, end condition met')
      end

      it 'auto-passes when the goal is met by the program purchase over two turns (2 shares)' do
        game = fixture_at_action(23, clear_cache: true)
        player = game.current_entity
        corp = game.corporation_by_id('B&O')
        program = enable_program(game, player, corp, until_condition: 2)

        expect(program.auto_actions.map(&:type)).to eq(['buy_shares'])
        expect(player.num_shares_of(corp)).to eq(1)
        expect(game.programmed_actions[player]).to eq([program])

        trigger = pass_until_auto_for(game, player)
        expect(actions_for(trigger.auto_actions, player).map(&:type)).to eq(['buy_shares'])
        expect(player.num_shares_of(corp)).to eq(2)
        expect(game.programmed_actions[player]).to eq([program])

        trigger = pass_until_auto_for(game, player)
        target_actions = actions_for(trigger.auto_actions, player)
        expect(target_actions.map(&:type)).to eq(%w[program_disable program_share_pass pass])
        expect(target_actions.first.reason).to eq('2 share(s) bought in B&O, end condition met')
      end

      it 'auto-passes when another player meets the goal after the program was set' do
        game = fixture_at_action(146, clear_cache: true)
        current = game.current_entity
        player = game.players.find { |p| p.name == 'Player 3' }
        corp = game.corporation_by_id('C&O')
        expect(corp.floated?).to be(false)

        program = Action::ProgramBuyShares.new(
          player,
          corporation: corp,
          until_condition: 'float',
          auto_pass_after: true
        )
        game.process_action(program, add_auto_actions: true).maybe_raise!
        expect(program.auto_actions).to be_empty
        expect(game.programmed_actions[player]).to eq([program])

        other = game.players.find { |p| p != current && p != player }
        game.share_pool.transfer_shares(ShareBundle.new(corp.ipo_shares.first(3)), other)
        share = corp.ipo_shares.first
        buy = Action::BuyShares.new(current, shares: [share], percent: share.percent)
        game.process_action(buy, add_auto_actions: true).maybe_raise!
        expect(corp.floated?).to be(true)

        pass = Action::Pass.new(game.current_entity)
        game.process_action(pass, add_auto_actions: true).maybe_raise!
        target_actions = actions_for(pass.auto_actions, player)
        expect(target_actions.map(&:type)).to eq(%w[program_disable program_share_pass pass])
        expect(target_actions.first.reason).to eq('C&O is floated')
      end

      it 'auto-passes when the goal is met by parring by hand' do
        game = fixture_at_action(23, clear_cache: true)
        player = game.players.find { |p| p.name == 'Player 3' }
        prr = game.corporation_by_id('PRR')
        program = Action::ProgramBuyShares.new(
          player,
          corporation: prr,
          until_condition: 1,
          auto_pass_after: true
        )
        game.process_action(program).maybe_raise!

        share_price = game.stock_market.par_prices.find { |price| price.price == 90 }
        par = Action::Par.new(player, corporation: prr, share_price: share_price)
        game.process_action(par, add_auto_actions: true).maybe_raise!
        expect(player.num_shares_of(prr)).to be >= 1
        expect(game.programmed_actions[player]).to eq([program])

        trigger = pass_until_auto_for(game, player)
        target_actions = actions_for(trigger.auto_actions, player)
        expect(target_actions.map(&:type)).to eq(%w[program_disable program_share_pass pass])
        expect(target_actions.first.reason).to eq('1 share(s) bought in PRR, end condition met')
      end

      it 'does not auto-pass when the program is set again after its goal was met' do
        game = fixture_at_action(23, clear_cache: true)
        player = game.current_entity
        corp = game.corporation_by_id('B&O')
        first = enable_program(game, player, corp, until_condition: 1)
        expect(first.auto_actions.map(&:type)).to eq(['buy_shares'])
        expect(player.num_shares_of(corp)).to eq(1)
        expect(game.programmed_actions[player]).to eq([first])

        second = enable_program(game, player, corp, until_condition: 1)
        expect(second.auto_actions).to be_empty
        expect(game.programmed_actions[player]).to eq([second])

        trigger = pass_until_auto_for(game, player)
        target_actions = actions_for(trigger.auto_actions, player)
        expect(target_actions.map(&:type)).to eq(['program_disable'])
        expect(target_actions.first.reason).to eq('1 share(s) bought in B&O, end condition met')
        expect(game.programmed_actions[player]).to be_empty
      end

      it 'does not auto-pass when shares are unavailable from the chosen source' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        nyc = game.corporation_by_id('NYC')
        program = enable_program(game, player, nyc, until_condition: 1, from_market: true)

        expect(program.auto_actions.map(&:type)).to eq(['program_disable'])
        expect(program.auto_actions.first.reason).to eq('Cannot buy NYC from market')
        expect(game.programmed_actions[player]).to be_empty
      end

      it 'does not auto-pass when no shares are left' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        prr = game.corporation_by_id('PRR')
        other = game.players.find { |p| p != player }
        prr.ipo_shares.dup.each do |share|
          game.share_pool.transfer_shares(ShareBundle.new(share), other)
        end

        program = enable_program(game, player, prr, until_condition: 5)

        expect(program.auto_actions.map(&:type)).to eq(['program_disable'])
        expect(program.auto_actions.first.reason).to eq('Cannot buy PRR from IPO')
        expect(game.programmed_actions[player]).to be_empty
      end

      it 'leaves the program enabled without passing when no shares are affordable' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        nyc = game.corporation_by_id('NYC')
        player.spend(player.cash - 10, game.bank)

        program = enable_program(game, player, nyc, until_condition: 1)

        expect(program.auto_actions).to be_empty
        expect(game.programmed_actions[player]).to eq([program])
        expect(game.current_entity).to eq(player)
      end

      it 'leaves the program enabled without passing at the certificate limit' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        nyc = game.corporation_by_id('NYC')
        allow(game).to receive(:cert_limit).and_return(game.num_certs(player))

        program = enable_program(game, player, nyc, until_condition: 1)

        expect(program.auto_actions).to be_empty
        expect(game.programmed_actions[player]).to eq([program])
        expect(game.current_entity).to eq(player)
      end

      it 'does not auto-pass when another player takes an action that disables the program' do
        game = fixture_at_action(146, clear_cache: true)
        player = game.current_entity
        rival = game.players.find { |p| p.name == 'Player 3' }
        nyc = game.corporation_by_id('NYC')
        program = Action::ProgramBuyShares.new(
          rival,
          corporation: nyc,
          until_condition: 1,
          auto_pass_after: true
        )
        game.process_action(program).maybe_raise!

        share = player.shares.find { |s| s.corporation.ipoed && s.corporation != nyc && s.percent == 10 }
        game.process_action(Action::SellShares.new(player, shares: [share], percent: share.percent),
                            add_auto_actions: true).maybe_raise!
        pass = Action::Pass.new(player)
        game.process_action(pass, add_auto_actions: true).maybe_raise!

        expect(actions_for(pass.auto_actions, rival).map(&:type)).to eq(['program_disable'])
        expect(actions_for(pass.auto_actions, rival).first.reason).to eq('Shares were sold')
        expect(game.programmed_actions[rival]).to be_empty
      end
    end

    context '1830_game_end_bank' do
      it 'does not auto-pass in the next stock round when the goal was met when set in an operating round' do
        game = fixture_at_action(392, clear_cache: true)
        expect(game.round.class.short_name).to eq('OR')
        target = game.player_by_id(15_688)
        corp = game.corporation_by_id('NYC')
        expect(target.num_shares_of(corp)).to be >= 1

        program = Action::ProgramBuyShares.new(
          target,
          corporation: corp,
          until_condition: 1,
          auto_pass_after: true
        )
        game.process_action(program).maybe_raise!

        pass = Action::Pass.new(game.current_entity)
        game.process_action(pass, add_auto_actions: true).maybe_raise!
        expect(game.round.class.short_name).to eq('SR')
        target_actions = actions_for(pass.auto_actions, target)
        expect(target_actions.map(&:type)).to eq(['program_disable'])
        expect(target_actions.first.reason).to eq('1 share(s) bought in NYC, end condition met')
      end

      it 'auto-passes in the next stock round when the goal was not met when set in an operating round' do
        game = fixture_at_action(392, clear_cache: true)
        expect(game.round.class.short_name).to eq('OR')
        target = game.player_by_id(15_688)
        corp = game.corporation_by_id('B&M')
        expect(target.num_shares_of(corp)).to eq(0)

        program = Action::ProgramBuyShares.new(
          target,
          corporation: corp,
          until_condition: 1,
          auto_pass_after: true
        )
        game.process_action(program).maybe_raise!

        pass = Action::Pass.new(game.current_entity)
        game.process_action(pass, add_auto_actions: true).maybe_raise!
        expect(game.round.class.short_name).to eq('SR')
        target_actions = actions_for(pass.auto_actions, target)
        expect(target_actions.map(&:type)).to eq(%w[buy_shares program_disable program_share_pass pass])
        expect(target_actions.find { |a| a.type == 'program_disable' }.reason).to eq(
          '1 share(s) bought in B&M, end condition met'
        )
        expect(target.num_shares_of(corp)).to eq(1)
      end
    end
  end
end
