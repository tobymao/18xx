# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1862::Game do
  describe '1862_game_end_stock_market' do
    def program_for(game, corporation, until_condition:, from_treasury: false, from_market: false)
      Engine::Action::ProgramBuyShares.new(
        game.current_entity,
        corporation: corporation,
        until_condition: until_condition,
        from_market: from_market,
        from_treasury: from_treasury
      )
    end

    it 'auto buys a separate treasury share at the market price' do
      game = fixture_at_action(533)
      corporation = game.corporation_by_id('N&S')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      step = game.round.active_step

      program = program_for(game, corporation, until_condition: until_condition, from_treasury: true)
      action = step.activate_program_buy_shares(player, program).first

      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
      expect(action.bundle.shares).to eq([corporation.treasury_shares.first])
      expect(action.bundle.price).to eq(44)
    end

    it 'auto buys a treasury share when shares also exist in the market' do
      game = fixture_at_action(533)
      corporation = game.corporation_by_id('N&S')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      step = game.round.active_step

      market_program = program_for(game, corporation, until_condition: until_condition, from_market: true)
      treasury_program = program_for(game, corporation, until_condition: until_condition, from_treasury: true)
      market_action = step.activate_program_buy_shares(player, market_program).first
      treasury_action = step.activate_program_buy_shares(player, treasury_program).first

      expect(market_action.bundle.owner).to eq(game.share_pool)
      expect(treasury_action.bundle.owner).to eq(corporation)
    end

    it 'pays the corporation the treasury share price when the program purchases' do
      game = fixture_at_action(533, clear_cache: true)
      corporation = game.corporation_by_id('N&S')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      bank_cash = game.bank.cash
      player_cash = player.cash
      corporation_cash = corporation.cash
      treasury_shares = corporation.treasury_shares.size
      player_shares = player.num_shares_of(corporation, ceil: false)
      program = program_for(game, corporation, until_condition: until_condition, from_treasury: true)

      game.process_action(program, add_auto_actions: true)
      game.maybe_raise!

      auto_action = program.auto_actions.find { |action| action.is_a?(Engine::Action::BuyShares) }
      expect(auto_action).not_to be_nil
      expect(auto_action.bundle.price).to eq(44)
      expect(game.log.last.message).to include('N&S from the Treasury for £44')
      expect(player.cash).to eq(player_cash - 44)
      expect(corporation.cash).to eq(corporation_cash + 44)
      expect(game.bank.cash).to eq(bank_cash)
      expect(player.num_shares_of(corporation, ceil: false)).to eq(player_shares + 1)
      expect(corporation.treasury_shares.size).to eq(treasury_shares - 1)
    end

    it 'keeps buying treasury-as-IPO shares through the IPO source' do
      game = fixture_at_action(533)
      corporation = game.corporation_by_id('WStI')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      step = game.round.active_step

      program = program_for(game, corporation, until_condition: until_condition)
      action = step.activate_program_buy_shares(player, program).first

      expect(corporation.ipo_is_treasury?).to be(true)
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
      expect(action.bundle.price).to eq(142)
    end
  end
end
