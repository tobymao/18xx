# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18NewEngland::Game do
  describe '73885' do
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

    it 'auto buys a treasury-only corporation' do
      game = fixture_at_action(476)
      corporation = game.corporation_by_id('B&A')

      expect(corporation.ipo_shares).to be_empty
      expect(game.share_pool.shares_by_corporation[corporation]).to be_empty
      expect(corporation.treasury_shares).not_to be_empty

      action = activate(game, corporation, sources: [:treasury])

      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
      expect(action.bundle.price).to eq(55)
    end

    it 'respects the order of all three sources' do
      game = fixture_at_action(340)
      corporation = game.corporation_by_id('D&H')

      ipo_first = activate(game, corporation, sources: %i[ipo treasury market])
      market_first = activate(game, corporation, sources: %i[market treasury ipo])
      treasury_first = activate(game, corporation, sources: %i[treasury market ipo])

      expect(ipo_first.bundle.owner).to eq(game.bank)
      expect(market_first.bundle.owner).to eq(game.share_pool)
      expect(treasury_first.bundle.owner).to eq(corporation)
      expect(treasury_first.bundle.price).to eq(180)
    end

    it 'uses the next source when the first is empty' do
      game = fixture_at_action(476)
      corporation = game.corporation_by_id('CN')

      action = activate(game, corporation, sources: %i[ipo treasury])

      expect(corporation.ipo_shares).to be_empty
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
    end

    it 'disables only when none of the selected sources can supply a share' do
      game = fixture_at_action(476)
      corporation = game.corporation_by_id('NYC')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = program_for(game, corporation, until_condition: until_condition, sources: %i[ipo treasury])

      result = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(corporation.ipo_shares).to be_empty
      expect(corporation.treasury_shares).to be_empty
      expect(game.share_pool.shares_by_corporation[corporation]).not_to be_empty
      expect(result).to be_a(Engine::Action::ProgramDisable)
      expect(result.reason).to eq('Cannot buy NYC from IPO or Treasury')
    end

    it 'keeps an old saved program as one source with no switching' do
      game = fixture_at_action(476, clear_cache: true)
      corporation = game.corporation_by_id('NYC')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      h = {
        'corporation' => corporation.id,
        'until_condition' => until_condition,
        'from_market' => false,
        'auto_pass_after' => false,
      }
      program = Engine::Action::ProgramBuyShares.new(
        player,
        **Engine::Action::ProgramBuyShares.h_to_args(h, game)
      )

      result = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(program.sources).to be_nil
      expect(program.to_h.key?('sources')).to be(false)
      expect(result).to be_a(Engine::Action::ProgramDisable)
      expect(result.reason).to eq('Cannot buy NYC from IPO')

      market_program = Engine::Action::ProgramBuyShares.new(
        player,
        **Engine::Action::ProgramBuyShares.h_to_args(h.merge('from_market' => true), game)
      )
      market_action = game.round.active_step.activate_program_buy_shares(player, market_program).first

      expect(market_program.sources).to be_nil
      expect(market_action).to be_a(Engine::Action::BuyShares)
      expect(market_action.bundle.owner).to eq(game.share_pool)
    end

    it 'saves and loads a new multi-source program in order' do
      game = fixture_at_action(340, clear_cache: true)
      corporation = game.corporation_by_id('D&H')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = program_for(game, corporation,
                            until_condition: until_condition,
                            sources: %i[treasury market])

      h = program.to_h
      restored = Engine::Action::Base.action_from_h(h, game)
      action = game.round.active_step.activate_program_buy_shares(player, restored).first

      expect(h['sources']).to eq(%w[treasury market])
      expect(restored.sources).to eq(%i[treasury market])
      expect(restored.from_market).to be(false)
      expect(restored.to_s).to eq("Buy D&H from Treasury then market until #{until_condition} shares")
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(corporation)
    end
  end
end
