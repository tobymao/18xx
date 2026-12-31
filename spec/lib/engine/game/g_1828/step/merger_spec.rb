# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1828::Step::Merger do
    let(:game) { Game::G1828::Game.new(%w[a b c]) }
    let(:player_a) { game.players[0] }
    let(:player_b) { game.players[1] }
    let(:player_c) { game.players[2] }
    let(:bm) { game.corporation_by_id('B&M') }
    let(:erie) { game.corporation_by_id('ERIE') }
    let(:system) { game.corporations.find(&:system?) }
    let(:step) { game.round.steps.find { |s| s.is_a?(described_class) } }

    let(:other_holder) { Class.new { include ShareHolder }.new }

    before do
      game.players.each { |player| player.set_cash(10_000, game.bank) }
      [bm, erie].each do |corporation|
        game.par_corporation(corporation, game.par_prices.first)
        corporation.ipoed = true
        corporation.floated = true
        corporation.owner = player_a
      end
      game.instance_variable_set(:@round, game.send(:stock_round))
      game.round.setup
    end

    def give_president(corporation, holder)
      corporation.shares.find(&:president).transfer(holder)
    end

    def give_singles(corporation, holder, count)
      corporation.shares.reject(&:president).take(count).each { |share| share.transfer(holder) }
    end

    def merge_into(merger, target)
      game.round.acting_player = player_a
      game.round.merge_initiator = merger
      step.active_entities
      step.process_merge(Action::Merge.new(merger, corporation: target))
    end

    def choose(player, choice)
      step.process_choose(Action::Choose.new(player, choice: step.choices.find { |c| c.start_with?(choice) }))
    end

    def singles(holder, corporation)
      holder.shares_of(corporation).reject(&:president)
    end

    context "when a player's only B&M holding is the president's share" do
      before do
        give_president(bm, player_a)
        give_president(erie, player_a)
        give_singles(erie, player_a, 1)
      end

      it 'offers to split it for the odd share' do
        merge_into(bm, erie)

        expect(step.choices).to eq(["B&M ($79), split president's share", 'ERIE ($79)'])
      end

      it 'keeps a B&M single after splitting it with the IPO' do
        merge_into(bm, erie)
        choose(player_a, 'B&M')

        expect(player_a.shares_of(bm)).to eq(singles(player_a, bm))
        expect(player_a.num_shares_of(bm)).to eq(1)
        expect(player_a.num_shares_of(erie)).to eq(0)
        expect(player_a.num_shares_of(system)).to eq(2)
      end

      it 'keeps the ERIE single when choosing not to split' do
        merge_into(bm, erie)
        choose(player_a, 'ERIE')

        expect(player_a.num_shares_of(bm)).to eq(0)
        expect(player_a.num_shares_of(erie)).to eq(1)
        expect(player_a.num_shares_of(system)).to eq(2)
      end

      it 'splits it with the bank pool when the IPO has no singles' do
        give_singles(bm, game.share_pool, 8)
        merge_into(bm, erie)
        choose(player_a, 'B&M')

        expect(game.share_pool.shares_of(bm).any?(&:president)).to be(true)
        expect(player_a.num_shares_of(bm)).to eq(1)
      end

      it 'splits it with another player before the IPO' do
        give_singles(bm, player_b, 2)
        merge_into(bm, erie)
        choose(player_a, 'B&M')

        expect(game.log.map(&:message)).to include("a trades president's share of B&M to b for 2 shares of B&M")
      end

      it 'lets the player choose which other player to split it with' do
        give_singles(bm, player_b, 2)
        give_singles(bm, player_c, 2)
        merge_into(bm, erie)
        choose(player_a, 'B&M')
        expect(step.choices).to eq(%w[b c])

        choose(player_a, 'c')
        expect(game.log.map(&:message)).to include("a trades president's share of B&M to c for 2 shares of B&M")
      end

      it 'keeps the ERIE single when nobody has two B&M singles to trade' do
        give_singles(bm, player_b, 1)
        give_singles(bm, player_c, 1)
        give_singles(bm, game.share_pool, 1)
        singles(bm, bm).drop(1).each { |share| share.transfer(other_holder) }
        merge_into(bm, erie)

        expect(game.log.map(&:message)).not_to include('a chooses which odd share to retain for trading up')
        expect(player_a.num_shares_of(erie)).to eq(1)
      end
    end

    it "exchanges a lone president's share of the surviving corporation for one system share" do
      give_president(bm, player_a)
      give_president(erie, player_b)
      give_singles(erie, player_b, 3)
      merge_into(bm, erie)

      expect(player_a.num_shares_of(system)).to eq(1)
    end

    it 'does not let the bank pool trade with itself for a pair' do
      give_president(bm, player_a)
      give_singles(bm, player_a, 1)
      give_singles(erie, player_a, 3)
      give_president(erie, game.share_pool)
      give_singles(erie, game.share_pool, 1)
      give_singles(bm, game.share_pool, 1)
      bm.shares.dup.each { |share| share.transfer(other_holder) }
      merge_into(bm, erie)

      expect(game.log.map(&:message)).to include('Market exchanges 1 B&M share for 1 system share')
    end

    it 'sells the odd share when no single of the surviving corporation is left to trade up with' do
      give_president(erie, player_a)
      give_singles(erie, player_a, 1)
      give_president(bm, game.share_pool)
      give_singles(bm, player_b, 3)
      give_singles(erie, player_b, 2)
      bm.shares.dup.each { |share| share.transfer(other_holder) }
      cash = player_a.cash
      merge_into(bm, erie)
      choose(player_b, 'ERIE')

      expect(player_a.cash).to eq(cash + erie.share_price.price)
    end

    it "does not give the system president's share for a single system share" do
      give_president(erie, player_a)
      give_singles(erie, player_a, 1)
      give_singles(bm, player_a, 2)
      give_president(bm, player_b)
      merge_into(bm, erie)
      choose(player_a, 'B&M')

      expect(player_a.num_shares_of(system)).to eq(2)
    end
  end
end
