# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:player_a) { game.players[0] }
    let(:player_b) { game.players[1] }
    let(:player_c) { game.players[2] }
    let(:acl) { game.corporation_by_id('ACL') }
    let(:salr) { game.corporation_by_id('SALR') }
    let(:cg) { game.corporation_by_id('CG') }
    let(:round) { game.round }
    let(:market) { game.stock_market }

    # A price that counts toward the certificate limit, one step above one that does not.
    let(:price_above_limit_zone) do
      market.market.flatten.compact.find do |space|
        acl.share_price = space
        space.counts_for_limit && !market.find_share_price(acl, [:down]).counts_for_limit
      end
    end

    def give(player, shares)
      game.share_pool.buy_shares(player, ShareBundle.new(shares), exchange: :free)
    end

    def start(corporation, president, price: price_above_limit_zone)
      game.par_corporation(corporation, price)
      corporation.ipoed = true
      give(president, [corporation.presidents_share])
    end

    def sell(player, corporation, shares = 1)
      bundle = game.bundles_for_corporation(player, corporation).find { |b| b.num_shares == shares && !b.presidents_share }
      round.process_action(
        Action::SellShares.new(player, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent)
      )
    end

    def protect(player)
      bundle = game.sell_queue.first.first
      round.process_action(
        Action::BuyShares.new(player, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent)
      )
    end

    before do
      game.send(:next_round!)
      game.instance_variable_set(:@turn, 2)
    end

    describe 'when shares are sold' do
      before do
        start(salr, player_b)
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
      end

      it 'moves the price down at once, as in any sale' do
        original = salr.share_price

        sell(player_a, salr)

        expect(salr.share_price.price).to be < original.price
      end

      it 'queues the sale with the price it started from' do
        original = salr.share_price

        sell(player_a, salr)

        expect(game.sell_queue.first[3]).to eq(original)
      end

      it 'counts the seller\'s remaining shares at the fallen price' do
        expect(game.num_certs(player_a)).to eq(2)

        sell(player_a, salr)

        expect(game.num_certs(player_a)).to eq(0)
      end

      it 'counts the corporation at its original price for the president deciding whether to price protect' do
        sell(player_a, salr)

        expect(game.num_certs(player_b)).to eq(0)
        expect(game.num_certs(player_b, price_protecting: true)).to eq(1)
      end
    end

    describe 'when the president price protects' do
      before do
        start(salr, player_b)
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
        @original = salr.share_price
        sell(player_a, salr)
        round.process_action(Action::Pass.new(player_a))
        protect(player_b)
      end

      it 'restores the price to where it was before the sale' do
        expect(salr.share_price).to eq(@original)
        expect(game.sell_queue).to be_empty
      end

      it 'counts the seller\'s remaining shares again' do
        expect(game.num_certs(player_a)).to eq(1)
      end

      it 'gives the president the shares sold' do
        expect(player_b.shares_of(salr).sum(&:percent)).to eq(30)
      end
    end

    describe 'when other corporations share the price' do
      before do
        start(salr, player_b)
        start(acl, player_c)
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
        @original = salr.share_price
        @stack = @original.corporations.dup
        sell(player_a, salr)
        round.process_action(Action::Pass.new(player_a))
      end

      it 'puts the corporation back in its place among them when the president price protects' do
        expect(@stack).to eq([salr, acl])

        protect(player_b)

        expect(salr.share_price).to eq(@original)
        expect(@original.corporations).to eq(@stack)
      end
    end

    describe 'when the sale takes the price to the bottom of the market' do
      let(:bottom_price) do
        market.market.flatten.compact.find do |space|
          space.price.positive? && market.share_price(market.down(salr, space.coordinates))&.price&.zero?
        end
      end

      def act(action)
        game.process_action(action)
      end

      before do
        start(salr, player_b, price: bottom_price)
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
        @original = salr.share_price
        bundle = game.bundles_for_corporation(player_a, salr).find { |b| b.num_shares == 1 && !b.presidents_share }
        act(Action::SellShares.new(player_a, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent))
        act(Action::Pass.new(player_a))
      end

      it 'waits for the president before closing the corporation' do
        expect(salr).not_to be_closed
        expect(salr.share_price.price).to eq(0)
        expect(game.sell_queue.size).to eq(1)
      end

      it 'closes the corporation when the president does not price protect' do
        act(Action::Pass.new(player_b))

        expect(salr).to be_closed
      end

      it 'keeps the corporation open and restores the price when the president price protects' do
        bundle = game.sell_queue.first.first
        act(Action::BuyShares.new(player_b, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent))

        expect(salr).not_to be_closed
        expect(salr.share_price).to eq(@original)
      end
    end

    describe 'when a player goes bankrupt and has to sell their shares' do
      let(:operating_round) { game.send(:new_operating_round) }

      before do
        start(acl, player_a)
        start(salr, player_b)
        start(cg, player_c)
        acl.floated = true
        [salr, cg].each do |corporation|
          corporation.instance_variable_set(:@operating_history, { [1, 1] => :ran })
          give(player_a, corporation.ipo_shares.reject(&:president).first(1))
        end
        @originals = [salr, cg].to_h { |corporation| [corporation, corporation.share_price] }
        allow(game).to receive(:operating_order).and_return([acl])
        allow(game).to receive(:can_go_bankrupt?).and_return(true)
        allow(game).to receive(:sellable_bundles) { |player, corporation| game.bundles_for_corporation(player, corporation) }
        game.instance_variable_set(:@round, operating_round)
        game.process_action(Action::Bankrupt.new(acl))
      end

      it 'does not end the game until the presidents have decided on the shares sold' do
        expect(game.finished).to be(false)
        expect(game.round.active_step).to be_a(Game::G1832::Step::PriceProtection)
        expect(game.round.current_entity).to eq(player_b)
        expect(game.sell_queue.size).to eq(2)
      end

      it 'ends the game after the last president has decided' do
        bundle = game.sell_queue.first.first
        game.process_action(Action::BuyShares.new(player_b, shares: bundle.shares, share_price: bundle.price_per_share,
                                                            percent: bundle.percent))
        game.process_action(Action::Pass.new(player_c))

        expect(game.finished).to be(true)
        expect(game.game_end_reason).to eq(:bankrupt)
        expect(salr.share_price).to eq(@originals[salr])
        expect(cg.share_price).not_to eq(@originals[cg])
      end

      it 'does not let the bankrupt player price protect their own sales' do
        expect(game.round.current_entity).not_to eq(player_a)
        expect(game.round.active_step.actions(player_a)).to be_empty
      end
    end

    describe 'when the president does not price protect' do
      before do
        start(salr, player_b)
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
        sell(player_a, salr)
        @fallen = salr.share_price
        round.process_action(Action::Pass.new(player_a))
        round.process_action(Action::Pass.new(player_b))
      end

      it 'leaves the price where the sale put it' do
        expect(salr.share_price).to eq(@fallen)
        expect(game.sell_queue).to be_empty
      end
    end

    describe 'when the president sells shares of their own corporation' do
      before do
        start(salr, player_b)
        give(player_b, salr.ipo_shares.reject(&:president).first(2))
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
        round.process_action(Action::Pass.new(player_a))
        @original = salr.share_price
        sell(player_b, salr)
        @fallen = salr.share_price
        round.process_action(Action::Pass.new(player_b))
      end

      it 'does not let them price protect their own sale' do
        expect(game.sell_queue).to be_empty
        expect(salr.share_price).to eq(@fallen)
        expect(@fallen).not_to eq(@original)
      end

      it 'lets them price protect another player\'s later sale of the same corporation' do
        round.process_action(Action::Pass.new(player_c))
        sell(player_a, salr)
        round.process_action(Action::Pass.new(player_a))

        expect(round.active_step).to be_a(Game::G1832::Step::PriceProtection)
        expect(round.current_entity).to eq(player_b)
        expect(round.active_step.actions(player_b)).to eq(%w[buy_shares pass])
      end
    end

    describe 'when shares of several corporations are sold in one turn' do
      before do
        start(acl, player_a)
        start(salr, player_b)
        start(cg, player_c)
        [acl, salr, cg].each { |corporation| give(player_a, corporation.ipo_shares.reject(&:president).first(1)) }
        give(player_b, cg.ipo_shares.reject(&:president).first(1))
        @originals = [acl, salr, cg].to_h { |corporation| [corporation, corporation.share_price] }
        [acl, salr, cg].each { |corporation| sell(player_a, corporation) }
        round.process_action(Action::Pass.new(player_a))
      end

      it 'has every price fallen while the presidents decide, the seller\'s own sale already settled' do
        expect(round.active_step).to be_a(Game::G1832::Step::PriceProtection)
        expect(round.current_entity).to eq(player_b)
        expect([acl, salr, cg].map { |corporation| corporation.share_price == @originals[corporation] }).to eq([false] * 3)
      end

      it 'counts only the corporation being protected at its original price' do
        expect(game.num_certs(player_b)).to eq(0)
        expect(game.num_certs(player_b, price_protecting: true)).to eq(1)
      end

      it 'restores each corporation as its president protects it, and no other' do
        protect(player_b)

        expect(salr.share_price).to eq(@originals[salr])
        expect(cg.share_price).not_to eq(@originals[cg])
        expect(acl.share_price).not_to eq(@originals[acl])
      end
    end

    describe 'at a soft ledge' do
      let(:ledge_price) do
        market.market.flatten.compact.find do |space|
          r, c = space.coordinates
          space.type != :ignore_one_sale && market.market.dig(r + 1, c)&.type == :ignore_one_sale && space.counts_for_limit
        end
      end

      before do
        start(salr, player_b, price: ledge_price)
        give(player_a, salr.ipo_shares.reject(&:president).first(2))
      end

      it 'does not move the price for a single share' do
        sell(player_a, salr)

        expect(salr.share_price).to eq(ledge_price)
        expect(game.log.map(&:message)).to include('SALR hits the ledge')
      end

      it 'moves the price once for two shares sold together' do
        sell(player_a, salr, 2)

        row, column = ledge_price.coordinates
        expect(salr.share_price).to eq(market.share_price([row + 2, column]))
      end
    end
  end
end
