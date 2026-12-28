# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1870::Game do
  describe '1870_game_end_bank' do
    it 'refuses a treasury source even when own shares are held' do
      game = fixture_at_action(185)
      corporation = game.corporation_by_id('MKT')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = Engine::Action::ProgramBuyShares.new(
        player,
        corporation: corporation,
        until_condition: until_condition,
        sources: [:treasury]
      )

      result = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(corporation.treasury_shares).not_to be_empty
      expect(game.buyable_treasury_shares(corporation)).to be_empty
      expect(result).to be_a(Engine::Action::ProgramDisable)
      expect(result.reason).to eq('Cannot buy MKT from Treasury')
    end

    it 'does not treat own shares in an operating round as buyable treasury shares' do
      game = fixture_at_action(237)
      corporation = game.corporation_by_id('MP')

      expect(game.round.stock?).to be(false)
      expect(corporation.treasury_shares).not_to be_empty
      expect(game.buyable_treasury_shares(corporation)).to be_empty
    end
  end
end
