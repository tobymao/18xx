# frozen_string_literal: true

require 'spec_helper'

module Engine
  module Game
    module GFrost1831
      describe Game do
        let(:game) { Engine::Game::GFrost1831::Game.new(%w[P1 P2 P3], id: 1) }
        let(:p1) { game.players[0] }
        let(:p2) { game.players[1] }
        let(:cm) { game.corporation_by_id('CM') }

        def give_shares(corporation, player, count)
          corporation.ipo_shares.reject(&:president).first(count).each { |share| share.transfer(player) }
        end

        def step
          game.round.steps.find { |s| s.is_a?(GFrost1831::Step::BuySellParShares) }
        end

        before do
          game.par_corporation(cm, game.stock_market.par_prices.first)
          cm.presidents_share.transfer(p2)
          cm.owner = p2
          cm.ipoed = true
          give_shares(cm, p2, 1)
          game.instance_variable_set(:@round, game.stock_round)
          game.round.goto_entity!(p1)
        end

        it 'lets a player at the certificate limit buy the share that makes them President' do
          give_shares(cm, p1, 3)
          allow(game).to receive(:cert_limit).and_return(game.num_certs(p1))
          share = cm.ipo_shares.reject(&:president).first

          expect(step.can_buy?(p1, share.to_bundle)).to be(true)

          game.process_action(Engine::Action::BuyShares.new(p1, shares: share, percent: share.percent))

          expect(game.exception).to be_nil
          expect(cm.owner).to eq(p1)
          expect(game.num_certs(p1)).to eq(game.cert_limit(p1))
        end

        it 'keeps the limit when the purchase only ties the President' do
          give_shares(cm, p1, 2)
          allow(game).to receive(:cert_limit).and_return(game.num_certs(p1))

          expect(step.can_buy?(p1, cm.ipo_shares.reject(&:president).first.to_bundle)).to be(false)
        end
      end
    end
  end
end
