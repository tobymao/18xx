# frozen_string_literal: true

require 'spec_helper'
require './spec/support/price_protection_auto_buy'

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

    include_examples 'auto buy during price protection',
                     fixture: '1870/1870_game_end_bank', action: 285, president: 'Player 2', corporation: 'ATSF'

    it 'buys on the next turn after the player declines to price protect, when unconditional' do
      game, player, program = open_price_protection(unconditional: true)
      atsf = game.corporation_by_id('ATSF')
      bought = []

      5.times do
        break if player.num_shares_of(atsf).positive?

        game.process_action(Engine::Action::Pass.new(game.current_entity), add_auto_actions: true).maybe_raise!
        bought.concat(game.actions.last.auto_actions.select { |action| action.entity == player })
      end

      expect(bought.first).to be_a(Engine::Action::BuyShares)
      expect(bought.first.bundle.corporation).to eq(program.corporation)
      expect(player.num_shares_of(atsf)).to eq(1)
    end
  end
end
