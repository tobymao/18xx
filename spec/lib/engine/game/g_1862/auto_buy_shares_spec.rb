# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1862::Game do
  describe '1862_game_end_stock_market' do
    def program_for(game, corporation, until_condition:, sources: nil, from_market: false)
      Engine::Action::ProgramBuyShares.new(
        game.current_entity,
        corporation: corporation,
        until_condition: until_condition,
        from_market: from_market,
        sources: sources
      )
    end

    def activate(game, corporation, sources:, until_condition: nil)
      player = game.current_entity
      until_condition ||= player.num_shares_of(corporation, ceil: false) + 1
      program = program_for(game, corporation, until_condition: until_condition, sources: sources)
      game.round.active_step.activate_program_buy_shares(player, program).first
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
      program = program_for(game, corporation, until_condition: until_condition, sources: [:treasury])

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

    it 'respects source preference order' do
      game = fixture_at_action(533)
      corporation = game.corporation_by_id('N&S')

      market_first = activate(game, corporation, sources: %i[market treasury])
      treasury_first = activate(game, corporation, sources: %i[treasury market])

      expect(market_first.bundle.owner).to eq(game.share_pool)
      expect(treasury_first.bundle.owner).to eq(corporation)
      expect(treasury_first.bundle.price).to eq(44)
    end

    it 'moves to the next source when the first has mixed share sizes' do
      game = fixture_at_action(387, clear_cache: true)
      corporation = game.corporation_by_id('N&S')
      player = game.current_entity
      market_percents = game.share_pool.shares_by_corporation[corporation]
                        .select { |share| game.round.active_step.can_buy?(player, share.to_bundle) }
                        .map(&:percent).uniq.sort

      action = activate(game, corporation, sources: %i[market treasury])

      expect(market_percents).to eq([10, 30])
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
      expect(action.bundle.percent).to eq(10)
    end

    it 'keeps stopping an old program when its source has mixed share sizes' do
      game = fixture_at_action(387)
      corporation = game.corporation_by_id('N&S')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = program_for(game, corporation, until_condition: until_condition, from_market: true)

      result = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(result).to be_a(Engine::Action::ProgramDisable)
      expect(result.reason).to eq('Shares of different sizes exist, cannot auto buy N&S from market')
    end

    it 'uses the next selected source when the first is empty' do
      game = fixture_at_action(533)
      corporation = game.corporation_by_id('N&S')

      action = activate(game, corporation, sources: %i[ipo treasury])

      expect(corporation.ipo_shares).to be_empty
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
      expect(action.bundle.price).to eq(44)
    end

    it 'keeps treasury-as-IPO shares on the IPO source and refuses a separate treasury source' do
      game = fixture_at_action(533)
      corporation = game.corporation_by_id('WStI')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      step = game.round.active_step
      legacy_program = program_for(game, corporation, until_condition: until_condition)
      treasury_program = program_for(game, corporation, until_condition: until_condition, sources: [:treasury])

      legacy_action = step.activate_program_buy_shares(player, legacy_program).first
      refused = step.activate_program_buy_shares(player, treasury_program).first

      expect(corporation.ipo_is_treasury?).to be(true)
      expect(legacy_program.sources).to be_nil
      expect(legacy_action).to be_a(Engine::Action::BuyShares)
      expect(legacy_action.bundle.owner).to eq(corporation)
      expect(legacy_action.bundle.price).to eq(142)
      expect(refused).to be_a(Engine::Action::ProgramDisable)
      expect(refused.reason).to eq('Cannot buy WStI from Treasury')
    end
  end
end
