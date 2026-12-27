# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18NewEngland::Game do
  describe '73885' do
    def program_for(game, corporation, until_condition:, from_treasury: false, from_market: false)
      Engine::Action::ProgramBuyShares.new(
        game.current_entity,
        corporation: corporation,
        until_condition: until_condition,
        from_market: from_market,
        from_treasury: from_treasury
      )
    end

    def activate(game, corporation, **kwargs)
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = program_for(game, corporation, until_condition: until_condition, **kwargs)
      game.round.active_step.activate_program_buy_shares(player, program).first
    end

    it 'auto buys a treasury-only corporation' do
      game = fixture_at_action(476)
      corporation = game.corporation_by_id('B&A')

      expect(corporation.ipo_shares).to be_empty
      expect(game.share_pool.shares_by_corporation[corporation]).to be_empty
      expect(corporation.treasury_shares).not_to be_empty

      action = activate(game, corporation, from_treasury: true)

      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
      expect(action.bundle.price).to eq(55)
    end

    it 'auto buys from the treasury when shares are also in the market' do
      game = fixture_at_action(476)
      corporation = game.corporation_by_id('CN')

      market_action = activate(game, corporation, from_market: true)
      treasury_action = activate(game, corporation, from_treasury: true)

      expect(market_action.bundle.owner).to eq(game.share_pool)
      expect(treasury_action.bundle.owner).to eq(corporation)
      expect(treasury_action.bundle.price).to eq(110)
    end

    it 'distinguishes IPO, market, and treasury shares' do
      game = fixture_at_action(340)
      corporation = game.corporation_by_id('D&H')

      ipo_action = activate(game, corporation)
      market_action = activate(game, corporation, from_market: true)
      treasury_action = activate(game, corporation, from_treasury: true)

      expect(ipo_action.bundle.owner).to eq(game.bank)
      expect(market_action.bundle.owner).to eq(game.share_pool)
      expect(treasury_action.bundle.owner).to eq(corporation)
      expect(treasury_action.bundle.price).to eq(180)
    end

    it 'round trips the from_treasury setting through serialization' do
      game = fixture_at_action(340)
      corporation = game.corporation_by_id('D&H')
      program = program_for(game, corporation, until_condition: 1, from_treasury: true)

      restored = Engine::Action::Base.action_from_h(program.to_h, game)

      expect(restored.from_treasury).to be(true)
      expect(restored.from_market).to be(false)
      expect(restored.to_s).to eq('Buy D&H from Treasury until 1 shares')
    end
  end
end
