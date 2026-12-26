# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18TN::Game do
    let(:game) { Game::G18TN::Game.new(%w[a b c], seed: 42) }
    let(:player) { game.players.first }
    let(:company) { game.company_by_id('LNR') }
    let(:corporation) { game.corporation_by_id('L&N') }

    before do
      company.owner = player
      player.companies << company
      game.after_buy_company(player, company, company.value)
    end

    it 'gives the share without closing the private before par' do
      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['L&N_0'])
      expect(corporation.ipoed).to be(false)
      expect(corporation.floated?).to be(false)
      expect(company.closed?).to be(false)
      expect(game.round.companies_pending_par).to eq([company])
      expect(game.round.active_step).to be_a(Step::CompanyPendingPar)
      expect(game.round.actions_for(player)).to include('par')
    end

    it 'floats L&N and closes the private after par' do
      share_price = game.stock_market.par_prices.find { |p| p.price == 90 }
      game.process_action(Action::Par.new(player, corporation: corporation, share_price: share_price))

      expect(game.exception).to be_nil
      expect(corporation.ipoed).to be(true)
      expect(corporation.floated?).to be(true)
      expect(corporation.par_price).to eq(share_price)
      expect(company.closed?).to be(true)
      expect(game.log.map(&:message)).to include('L&N floats')
      expect(game.log.map(&:message)).to include(
        'Louisville and Nashville Railroad private company closes as par set for L&N'
      )
    end
  end
end
