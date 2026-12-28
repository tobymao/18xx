# frozen_string_literal: true

require 'spec_helper'
require_relative 'system_context'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }

    describe 'a presidency change in a system with a vice-president certificate' do
      include_context 'with a system formed from ACL and SALR'

      let(:vp_cert) { system.vice_president_certs.first }

      def move(entity, shares)
        shares.each { |share| share.transfer(entity) }
      end

      it 'leaves the shares of every holder matching what share holders records' do
        move(player_c, [vp_cert, *regular_shares(2)])

        expect(holders.map { |holder| system.share_holders[holder] }).to eq(holders.map { |holder| holdings(holder) })
      end

      context 'when a sale hands the presidency to a player holding a vice-president certificate' do
        before do
          move(player_a, regular_shares(1))
          move(player_c, [vp_cert, *regular_shares(2)])
          act_as(player_a)
          sell(player_a, game.sellable_bundles(player_a, system).find { |bundle| bundle.percent == 5 })
        end

        it 'gives the old president exactly the 20% of the president\'s certificate' do
          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_c)
          expect(holdings(player_a)).to eq(20)
          expect(holdings(player_c)).to eq(25)
        end

        it 'keeps share holders in step with the certificates' do
          expect(holders.map { |holder| system.share_holders[holder] }).to eq(holders.map { |holder| holdings(holder) })
        end
      end

      context 'when a purchase takes the presidency' do
        before do
          move(player_c, [vp_cert, *regular_shares(1)])
          act_as(player_c)
          share = regular_shares(1).first
          game.process_action(Action::BuyShares.new(player_c, shares: [share], share_price: share.price_per_share, percent: 5))
        end

        it 'passes exactly 20% to the old president' do
          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_c)
          expect(holdings(player_a)).to eq(20)
          expect(holdings(player_c)).to eq(25)
        end

        it 'keeps share holders in step with the certificates' do
          expect(holders.map { |holder| system.share_holders[holder] }).to eq(holders.map { |holder| holdings(holder) })
        end
      end

      context 'when a purchase ties the presidency using a vice-president certificate' do
        def buy_for(player)
          act_as(player)
          share = regular_shares(1).first
          game.process_action(Action::BuyShares.new(player, shares: [share], share_price: share.price_per_share, percent: 5))
        end

        it 'leaves the incumbent president in place' do
          move(player_b, [vp_cert, *regular_shares(1)])
          buy_for(player_b)

          expect(game.exception).to be_nil
          expect(holdings(player_b)).to eq(holdings(player_a))
          expect(system.owner).to eq(player_a)
        end

        it 'hands over the presidency once the holder has more' do
          move(player_b, [vp_cert, *regular_shares(2)])
          buy_for(player_b)

          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_b)
          expect(holdings(player_a)).to eq(20)
        end
      end

      context 'when the president also holds a vice-president certificate' do
        before do
          move(player_a, [vp_cert])
          move(player_c, regular_shares(4))
          act_as(player_a)
        end

        def offered_with_presidents_certificate
          game.sellable_bundles(player_a, system).select(&:presidents_share).map(&:percent)
        end

        it 'does not offer a sale that leaves the seller tied with the next holder and so still president' do
          expect(holdings(player_a)).to eq(30)
          expect(holdings(player_c)).to eq(25)
          expect(offered_with_presidents_certificate).to eq([10, 15, 20])
        end

        it 'hands over the presidency when part of the president\'s certificate is sold' do
          partial = game.sellable_bundles(player_a, system).find { |bundle| bundle.presidents_share && bundle.percent == 10 }
          sell(player_a, partial)

          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_c)
          expect(holders.map { |holder| system.share_holders[holder] }).to eq(holders.map { |holder| holdings(holder) })
        end
      end

      context 'when the president sells part of the president\'s certificate with a vice-president certificate in the market' do
        before do
          vp_cert.transfer(game.share_pool)
          move(player_a, regular_shares(1))
          move(player_c, regular_shares(3))
          act_as(player_a)
          sell(player_a, game.sellable_bundles(player_a, system).find { |bundle| bundle.percent == 10 })
        end

        it 'returns exactly the unsold 15% to the seller, in 5% shares' do
          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_c)
          expect(holdings(player_a)).to eq(15)
          expect(player_a.shares_of(system).map(&:percent)).to eq([5, 5, 5])
          expect(game.share_pool.shares_of(system)).to include(vp_cert)
        end

        it 'keeps share holders in step with the certificates' do
          expect(holders.map { |holder| system.share_holders[holder] }).to eq(holders.map { |holder| holdings(holder) })
        end
      end
    end

    describe 'forming a system' do
      include_context 'with a system formed from ACL and SALR'

      it 'lets the other component\'s president keep a vice-president certificate' do
        expect(system.owner).to eq(player_a)
        expect(player_a.shares_of(system).map(&:id)).to eq(%w[AMTK_0])
        expect(system.vice_president_certs.map(&:owner)).to eq([player_b])
        expect(game.bank.shares_of(system).map(&:id)).to include('ACL_0')
      end
    end

    describe 'forming a system when one player was president of both components' do
      let(:player_a) { game.players[0] }
      let(:player_b) { game.players[1] }
      let(:acl) { game.corporation_by_id('ACL') }
      let(:salr) { game.corporation_by_id('SALR') }
      let(:system) { game.corporation_by_id('AMTK') }

      before do
        game.send(:next_round!)
        game.instance_variable_set(:@turn, 2)
        par = game.stock_market.par_prices.find { |p| p.price == 100 }
        [acl, salr].each do |corp|
          game.par_corporation(corp, par)
          corp.ipoed = true
        end
        game.share_pool.buy_shares(player_a, ShareBundle.new([acl.presidents_share]), exchange: :free)
        game.share_pool.buy_shares(player_a, ShareBundle.new([salr.presidents_share]), exchange: :free)
        game.share_pool.buy_shares(player_b, ShareBundle.new(acl.ipo_shares.reject(&:president).first(1)), exchange: :free)

        game.perform_system_formation(acl, salr, system)
      end

      it 'merges both vice-president certificates into the president\'s certificate' do
        expect(system.owner).to eq(player_a)
        expect(player_a.shares_of(system).map(&:id)).to eq(%w[AMTK_0])
        expect(system.vice_president_certs).to be_empty
        expect(game.bank.shares_of(system).map(&:id)).to include('ACL_0', 'SALR_0')
      end
    end

    describe 'a system with two vice-president certificates' do
      include_context 'with a system presided over by a third player'

      def buy_regular_share(player)
        act_as(player)
        share = regular_shares(1).first
        game.process_action(Action::BuyShares.new(player, shares: [share], share_price: share.price_per_share, percent: 5))
      end

      def share_holders_match_certificates
        expect(holders.map { |holder| system.share_holders[holder] }).to eq(holders.map { |holder| holdings(holder) })
      end

      it 'leaves each component president with a vice-president certificate when a third player takes the presidency' do
        expect(system.owner).to eq(player_c)
        expect(system.vice_president_certs.map(&:owner)).to contain_exactly(player_a, player_b)
        expect(holders.map { |holder| holdings(holder) }).to eq([10, 10, 20, 0])
        expect(player_c.shares_of(system).map(&:id)).to eq(%w[AMTK_0])
        share_holders_match_certificates
      end

      context 'when a player holding one of the vice-president certificates overtakes the president' do
        before do
          regular_shares(3).each { |share| share.transfer(player_a) }
          buy_regular_share(player_a)
        end

        it 'hands over the presidency and leaves the other vice-president certificate with its holder' do
          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_a)
          expect(holdings(player_a)).to eq(30)
          expect(holdings(player_c)).to eq(20)
          expect(system.vice_president_certs.map(&:owner)).to include(player_b)
          expect(holdings(player_b)).to eq(10)
          share_holders_match_certificates
        end
      end

      context 'when the president holds only the president\'s certificate and one player holds both VP certificates' do
        before do
          system.vice_president_certs.each { |cert| cert.transfer(player_a) }
          act_as(player_c)
        end

        def offered_percents
          game.sellable_bundles(player_c, system).select(&:presidents_share).map(&:percent)
        end

        it 'does not offer a partial sale the market could not return the unsold part for' do
          expect(offered_percents).to eq([10, 20])
        end

        it 'hands over the presidency and returns the unsold 10% as a vice-president certificate' do
          partial = game.sellable_bundles(player_c, system).find { |bundle| bundle.presidents_share && bundle.percent == 10 }
          sell(player_c, partial)

          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_a)
          expect(holdings(player_c)).to eq(10)
          expect(holdings(player_a)).to eq(20)
          share_holders_match_certificates
        end

        it 'offers a 5% partial sale once the market holds a 5% share to make change with' do
          regular_shares(1).each { |share| share.transfer(game.share_pool) }

          expect(offered_percents).to eq([5, 10, 15, 20])
        end
      end

      context 'when one player holds both vice-president certificates and overtakes the president' do
        before do
          system.vice_president_certs.each { |cert| cert.transfer(player_a) }
          regular_shares(1).each { |share| share.transfer(player_a) }
          buy_regular_share(player_a)
        end

        it 'gives the old president exactly the 20% of the president\'s certificate' do
          expect(game.exception).to be_nil
          expect(system.owner).to eq(player_a)
          expect(holdings(player_a)).to eq(30)
          expect(holdings(player_c)).to eq(20)
          expect(holdings(player_b)).to eq(0)
          share_holders_match_certificates
        end
      end
    end
  end
end
