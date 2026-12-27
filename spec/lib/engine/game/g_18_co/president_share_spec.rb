# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18CO::Game do
    let(:game) { Game::G18CO::Game.new(%w[a b c], seed: 42) }
    let(:player) { game.players.first }
    let(:company) { game.company_by_id('DRGR') }
    let(:corporation) { game.corporation_by_id('DSNG') }
    let(:step) { game.round.active_step }

    it 'does not float DSNG before it has a par price' do
      expect { step.send(:buy_company, player, company, company.value) }.not_to raise_error

      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['DSNG_0'])
      expect(corporation.ipoed).to be(false)
      expect(corporation.floated?).to be(false)
      expect(corporation.par_price).to be_nil
      expect(game.round.companies_pending_par).to eq([company])
      expect(game.log.map(&:message)).not_to include('DSNG floats')
    end

    it 'floats DSNG when the par price is chosen' do
      step.send(:buy_company, player, company, company.value)
      share_price = game.par_prices(corporation).find { |p| p.price == 75 }
      game.process_action(Action::Par.new(player, corporation: corporation, share_price: share_price))

      expect(game.exception).to be_nil
      expect(corporation.ipoed).to be(true)
      expect(corporation.floated?).to be(true)
      expect(corporation.par_price).to eq(share_price)
      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['DSNG_0'])
      expect(game.round.companies_pending_par).to be_empty
      expect(game.log.map(&:message)).to include('DSNG floats')
    end
  end
end
