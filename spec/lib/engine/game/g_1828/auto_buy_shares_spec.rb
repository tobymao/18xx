# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1828::Game do
  describe '1828Games_game_end_bankrupt' do
    it 'refuses a treasury source even when the system holds an unbuyable treasury share' do
      game = fixture_at_action(422)
      corporation = game.corporation_by_id('NYC-PRR')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = Engine::Action::ProgramBuyShares.new(
        player,
        corporation: corporation,
        until_condition: until_condition,
        sources: [:treasury]
      )

      result = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(corporation.system?).to be(true)
      expect(corporation.treasury_shares.any? { |share| !share.buyable }).to be(true)
      expect(game.buyable_treasury_shares(corporation)).to be_empty
      expect(result).to be_a(Engine::Action::ProgramDisable)
      expect(result.reason).to eq('Cannot buy NYC from Treasury')
    end

    it 'does not treat the system treasury share as buyable in an operating round' do
      game = fixture_at_action(437)
      corporation = game.corporation_by_id('NYC-PRR')

      expect(game.round.stock?).to be(false)
      expect(corporation.treasury_shares.any? { |share| !share.buyable }).to be(true)
      expect(game.buyable_treasury_shares(corporation)).to be_empty
    end
  end
end
