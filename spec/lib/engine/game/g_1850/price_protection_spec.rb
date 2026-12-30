# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1850::Game do
    let(:game) { Game::G1850::Game.new(%w[a b c], seed: 1) }
    let(:market) { game.stock_market }
    let(:corporation) { game.corporation_by_id('UP') }
    let(:seller) { game.players[0] }
    let(:president) { game.players[1] }

    def give(player, shares)
      game.share_pool.buy_shares(player, ShareBundle.new(shares), exchange: :free)
    end

    def start(corporation, president, price)
      game.par_corporation(corporation, market.par_prices.find { |p| p.price == 100 })
      corporation.ipoed = true
      give(president, [corporation.presidents_share])
      market.move(corporation, price.coordinates, force: true)
    end

    describe 'shares sold during emergency train purchase' do
      def sell(shares)
        bundle = ShareBundle.new(seller.shares_of(corporation).reject(&:president).first(shares))
        game.sell_shares_and_change_price(bundle)
      end

      before do
        game.send(:next_round!)
        game.instance_variable_set(:@turn, 2)
        start(corporation, seller, market.share_price([1, 14]))
        corporation.ipo_shares.reject(&:president).first(5).each { |share| give(seller, [share]) }
        game.instance_variable_set(:@round, game.send(:new_operating_round))
      end

      it 'moves down one space for a single share' do
        sell(1)

        expect(corporation.share_price).to eq(market.share_price([2, 14]))
      end

      it 'stops just above the green area when two shares would land on its top row' do
        sell(2)

        expect(corporation.share_price).to eq(market.share_price([2, 14]))
        expect(corporation.share_price.price).to eq(200)
        expect(game.log.map(&:message)).to include('UP hits the ledge')
      end

      it 'moves down the full number of shares when several shares pass the top row' do
        sell(3)

        expect(corporation.share_price).to eq(market.share_price([4, 14]))
      end

      it 'moves down from a higher row across the full number of shares' do
        market.move(corporation, [0, 14], force: true)

        sell(2)

        expect(corporation.share_price).to eq(market.share_price([2, 14]))
      end

      it 'stops just above the green area when starting on the ledge' do
        market.move(corporation, [2, 14], force: true)

        sell(1)

        expect(corporation.share_price).to eq(market.share_price([2, 14]))
        expect(game.log.map(&:message)).to include('UP hits the ledge')
      end

      it 'passes into the green area when several shares are sold from the ledge' do
        market.move(corporation, [2, 14], force: true)

        sell(2)

        expect(corporation.share_price).to eq(market.share_price([4, 14]))
      end

      it 'stops at the bottom of a column' do
        market.move(corporation, [10, 6], force: true)

        sell(2)

        expect(corporation.share_price).to eq(market.share_price([10, 6]))
      end
    end

    describe 'price protection in the stock round' do
      before do
        game.send(:next_round!)
        game.instance_variable_set(:@turn, 2)
        start(corporation, president, market.share_price([2, 14]))
        give(seller, corporation.ipo_shares.reject(&:president).first(2))
      end

      def sell(shares)
        bundle = game.bundles_for_corporation(seller, corporation).find do |b|
          b.num_shares == shares && !b.presidents_share
        end
        game.round.process_action(
          Action::SellShares.new(seller, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent)
        )
        game.round.process_action(Action::Pass.new(seller))
      end

      it 'stops just above the green area when protection is declined for a single share' do
        sell(1)
        game.round.process_action(Action::Pass.new(president))

        expect(corporation.share_price).to eq(market.share_price([2, 14]))
        expect(game.log.map(&:message)).to include('UP hits the ledge')
      end

      it 'moves down two spaces when protection is declined for two shares from the ledge' do
        sell(2)
        game.round.process_action(Action::Pass.new(president))

        expect(corporation.share_price).to eq(market.share_price([4, 14]))
      end

      it 'leaves the price unchanged when the president protects the shares' do
        original = corporation.share_price
        sell(1)
        bundle = game.sell_queue.first.first
        game.round.process_action(
          Action::BuyShares.new(president, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent)
        )

        expect(corporation.share_price).to eq(original)
        expect(game.sell_queue).to be_empty
      end
    end
  end
end
