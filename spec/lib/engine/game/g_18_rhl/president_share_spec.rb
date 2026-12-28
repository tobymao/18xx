# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18Rhl::Game do
    let(:game) { Game::G18Rhl::Game.new(%w[a b c], seed: 42) }
    let(:player) { game.players.first }
    let(:company) { game.company_by_id('RhE') }
    let(:corporation) { game.corporation_by_id('RhE') }

    before do
      company.owner = player
      player.companies << company
      game.after_buy_company(player, company, 140)
    end

    it 'gives the president share and moves the three 10% shares to the market' do
      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['RhE_0'])
      expect(game.share_pool.shares_of(corporation).map(&:index)).to contain_exactly(1, 2, 3)
      expect(corporation.ipo_shares.map(&:index)).to contain_exactly(4, 5, 6, 7, 8)
      expect(corporation.ipoed).to be(false)
      expect(corporation.floated?).to be(false)
      expect(game.round.companies_pending_par).to eq([company])
    end

    it 'floats RhE and closes the private after par' do
      share_price = game.stock_market.par_prices.find { |p| p.price == 75 }
      game.process_action(Action::Par.new(player, corporation: corporation, share_price: share_price))

      expect(game.exception).to be_nil
      expect(corporation.ipoed).to be(true)
      expect(corporation.floated?).to be(true)
      expect(company.closed?).to be(true)
      expect(corporation.cash).to eq(140)
    end
  end
end
