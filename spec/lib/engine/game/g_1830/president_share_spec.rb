# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1830::Game do
    let(:game) { Game::G1830::Game.new(%w[a b c], seed: 42) }
    let(:player) { game.players.first }
    let(:company) { game.company_by_id('BO') }
    let(:corporation) { game.corporation_by_id('B&O') }

    before do
      company.owner = player
      player.companies << company
      game.after_buy_company(player, company, company.value)
    end

    it 'gives the buyer the president share before par' do
      expect(corporation.owner).to eq(player)
      expect(corporation.president?(player)).to be(true)
      expect(player.shares_of(corporation).map(&:id)).to eq(['B&O_0'])
      expect(player.percent_of(corporation)).to eq(20)
      expect(corporation.ipoed).to be(false)
      expect(corporation.floated?).to be(false)
      expect(corporation.par_price).to be_nil
      expect(game.float_str(corporation)).to eq('40% to float')
      expect(game.num_certs(player)).to eq(2)
      expect(game.player_shares_value(player)).to eq(0)
    end

    it 'sets the par price without moving the share again' do
      share_price = game.stock_market.par_prices.find { |p| p.price == 100 }
      game.process_action(Action::Par.new(player, corporation: corporation, share_price: share_price))

      expect(game.exception).to be_nil
      expect(corporation.par_price).to eq(share_price)
      expect(corporation.ipoed).to be(true)
      expect(corporation.owner).to eq(player)
      expect(player.shares_of(corporation).map(&:id)).to eq(['B&O_0'])
      expect(game.round.companies_pending_par).to be_empty
      expect(game.player_shares_value(player)).to eq(200)
    end
  end
end
