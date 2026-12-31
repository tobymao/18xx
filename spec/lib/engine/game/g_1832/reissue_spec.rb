# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Step::BuySellParShares do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:corporation) { game.corporation_by_id('ACL') }
    let(:step) { game.round.steps.find { |s| s.is_a?(described_class) } }

    def price_cell(price)
      game.stock_market.market.flatten.compact.find { |cell| cell.price == price }
    end

    before do
      game.send(:next_round!)
      game.par_corporation(corporation, game.stock_market.par_prices.find { |p| p.price == 100 })
      corporation.ipoed = true
    end

    def reissue_par(share_price, par: 100)
      corporation.share_price = price_cell(share_price)
      corporation.par_price = price_cell(par)
      step.issue_par(corporation).price
    end

    describe 'the par shares are reissued at' do
      [
        [100, 100, 100],
        [160, 100, 120],
        [225, 100, 160],
        [250, 82, 180],
        [300, 100, 200],
        [400, 100, 200],
        [82, 60, 68],
        [72, 55, 68],
      ].each do |share_price, par, expected|
        it "$#{expected} when the share price is $#{share_price} and the par is $#{par}" do
          expect(reissue_par(share_price, par: par)).to eq(expected)
        end
      end

      it 'never drops below the old par' do
        expect(reissue_par(76, par: 100)).to eq(100)
      end

      it 'is the price offered for the reissued shares' do
        corporation.share_price = price_cell(300)

        expect(step.issuable_shares(corporation).first.share_price).to eq(200)
      end
    end
  end
end
