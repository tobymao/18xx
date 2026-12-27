# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1870::Game do
    let(:game) { Game::G1870::Game.new(%w[a b c], seed: 42) }
    let(:player) { game.players.first }
    let(:company) { game.company_by_id('SLSF') }
    let(:corporation) { game.corporation_by_id('SLSF') }

    before do
      company.owner = player
      player.companies << company
    end

    it 'does not float SLSF before it has a par price' do
      expect { game.after_buy_company(player, company, company.value) }.not_to raise_error

      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['SLSF_0'])
      expect(corporation.ipoed).to be(false)
      expect(corporation.floated?).to be(false)
      expect(corporation.par_price).to be_nil
      expect(game.round.companies_pending_par).to eq([company])
      expect(game.round.actions_for(player)).to include('par')
      expect(game.log.map(&:message)).not_to include('SLSF floats')
    end

    it 'floats SLSF and closes the private after par' do
      game.after_buy_company(player, company, company.value)
      share_price = game.stock_market.par_prices.find { |p| p.price == 100 }
      game.process_action(Action::Par.new(player, corporation: corporation, share_price: share_price))

      expect(game.exception).to be_nil
      expect(corporation.ipoed).to be(true)
      expect(corporation.floated?).to be(true)
      expect(corporation.par_price).to eq(share_price)
      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['SLSF_0'])
      expect(company.closed?).to be(true)
      expect(game.log.map(&:message)).to include('SLSF floats')
    end
  end
end
