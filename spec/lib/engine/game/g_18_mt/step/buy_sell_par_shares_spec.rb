# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18MT::Step::BuySellParShares do
    let(:game) { Game::G18MT::Game.new(%w[a b c]) }
    let(:round) { game.stock_round }
    let(:step) { round.steps.find { |s| s.is_a?(described_class) } }
    let(:player) { round.current_entity }
    let(:milw) { game.corporation_by_id('MILW') }
    let(:np) { game.corporation_by_id('NP') }
    let(:gn) { game.corporation_by_id('GN') }
    let(:prices) { game.stock_market.market.flatten.compact }
    let(:yellow_price) { prices.find { |price| price.type == :no_cert_limit } }
    let(:white_price) { prices.find { |price| price.type.nil? } }

    def give_corporation_share!(holder, corporation)
      share = corporation.ipo_shares.reject(&:president).first
      game.share_pool.transfer_shares(share.to_bundle, holder, allow_president_change: false)
    end

    before do
      milw.owner = player
      np.share_price = yellow_price
      gn.share_price = white_price
      allow(game).to receive(:num_certs).and_return(game.cert_limit)
    end

    describe '#can_buy_any_corporate?' do
      it 'finds a yellow zone share held behind a share that counts toward the cert limit' do
        give_corporation_share!(milw, gn)
        give_corporation_share!(milw, np)

        expect(step.can_buy?(player, milw.corporate_shares.first.to_bundle)).to be(false)
        expect(step.can_buy_any_corporate?(player)).to be(true)
        expect(step.actions(player)).to include('buy_shares')
      end

      it 'is false when every corporate share counts toward the cert limit' do
        give_corporation_share!(milw, gn)

        expect(step.can_buy_any_corporate?(player)).to be(false)
      end
    end
  end
end
