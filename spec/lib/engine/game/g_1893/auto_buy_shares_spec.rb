# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1893::Game do
  describe '1893_game_end_bank' do
    it 'keeps legacy programs on the market despite empty IPO shares' do
      game = fixture_at_action(8)
      corporation = game.corporation_by_id('DE')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = Engine::Action::ProgramBuyShares.new(
        player,
        corporation: corporation,
        until_condition: until_condition,
        from_market: false
      )

      action = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(corporation.ipo_shares).to be_empty
      expect(program.sources).to be_nil
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(game.share_pool)
    end

    it 'buys a new program for AGV from the market despite reserved IPO shares' do
      game = fixture_at_action(57, clear_cache: true)
      corporation = game.corporation_by_id('AGV')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = Engine::Action::ProgramBuyShares.new(
        player,
        corporation: corporation,
        until_condition: until_condition,
        sources: [:ipo]
      )

      action = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(corporation.ipo_shares).not_to be_empty
      expect(corporation.ipo_shares.none?(&:buyable)).to be(true)
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(game.share_pool)
    end

    it 'does not auto buy a RAG share the FdSD owner cannot afford' do
      game = fixture_at_action(168, clear_cache: true)
      player = game.fdsd.owner
      player.spend(player.cash - 16, game.bank)
      program = Engine::Action::ProgramBuyShares.new(player, corporation: game.rag, until_condition: 1, sources: [:market])

      action = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(action).to be_a(Engine::Action::ProgramDisable)
      expect(action.reason).to eq('Cannot buy RAG from market')
    end
  end
end
