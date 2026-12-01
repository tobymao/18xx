# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe 'Corporation display while its president share is pending par' do
    let(:game) { Game::G1830::Game.new(%w[a b c]) }
    let(:player) { game.players.first }
    let(:baltimore_ohio_company) { game.company_by_id('BO') }
    let(:baltimore_ohio) { game.corporation_by_id('B&O') }

    it 'counts nothing before the company is won' do
      expect(game.pending_par_owner(baltimore_ohio)).to be_nil
      expect(game.pending_par_percent(baltimore_ohio)).to eq(0)
      expect(game.float_str(baltimore_ohio)).to eq('60% to float')
    end

    it 'counts the president share for the company owner and clears after par' do
      game.round.companies_pending_par << baltimore_ohio_company
      baltimore_ohio_company.owner = player

      expect(game.pending_par_owner(baltimore_ohio)).to eq(player)
      expect(game.pending_par_percent(baltimore_ohio)).to eq(20)
      expect(game.float_str(baltimore_ohio)).to eq('40% to float')

      game.round.companies_pending_par.shift

      expect(game.pending_par_owner(baltimore_ohio)).to be_nil
      expect(game.float_str(baltimore_ohio)).to eq('60% to float')
    end

    it 'logs that the buyer must par to receive the President\'s certificate' do
      game.after_buy_company(player, baltimore_ohio_company, 220)

      expect(game.log.last.message).to eq(
        "#{player.name} must choose a par price for B&O to receive its 20% President's certificate"
      )
    end
  end
end
