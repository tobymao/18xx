# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18Rhl::Game do
    let(:game) { Game::G18Rhl::Game.new(%w[a b c], seed: 1) }
    let(:keg) { game.corporation_by_id('KEG') }
    let(:challenger) { game.players[0] }
    let(:director) { game.players[1] }

    before do
      game.send(:next_round!)
      game.instance_variable_set(:@turn, 2)
      par = game.stock_market.par_prices.find { |price| price.price == 60 }
      game.par_corporation(keg, par)
      keg.ipoed = true
      keg.operating_history[1] = {}
      keg.owner = director
      game.round.instance_variable_set(:@entity_index, game.round.entities.index(director))
    end

    def give(entity, *share_ids)
      share_ids.each { |id| game.share_by_id(id).transfer(entity) }
    end

    def offered_bundles
      game.sellable_bundles(director, keg)
    end

    def percents(entity)
      entity.shares_of(keg).map(&:percent)
    end

    it 'does not offer a 30% director sale when the new director only has a 20% certificate' do
      give(director, 'KEG_0', 'KEG_3')
      give(challenger, 'KEG_2')

      expect(offered_bundles.map(&:percent)).to eq([20, 40])
    end

    it 'settles a 30% director sale with a 10% certificate from the new director' do
      give(director, 'KEG_0', 'KEG_3')
      give(challenger, 'KEG_1', 'KEG_4')
      bundle = offered_bundles.find { |candidate| candidate.percent == 30 }

      game.process_action(Action::SellShares.new(director, shares: bundle.shares, percent: 30)).maybe_raise!

      expect(keg.owner).to eq(challenger)
      expect(percents(director)).to eq([10])
      expect(percents(challenger)).to eq([20])
      expect(percents(game.share_pool)).to contain_exactly(20, 10)
    end

    it "offers a partial director sale that leaves the seller's own 10% certificate" do
      give(director, 'KEG_0', 'KEG_1')
      give(challenger, 'KEG_2')

      expect(offered_bundles.map(&:percent)).to eq([10, 20, 30])
    end

    it 'swaps a single 20% certificate when the new director holds two of them and one 10% certificate' do
      give(director, 'KEG_0', 'KEG_1', 'KEG_4', 'KEG_5')
      give(challenger, 'KEG_2', 'KEG_3', 'KEG_6')

      game.process_action(Action::SellShares.new(director, shares: game.share_by_id('KEG_1'), percent: 10)).maybe_raise!

      expect(keg.owner).to eq(challenger)
      expect(percents(director)).to contain_exactly(10, 10, 20)
      expect(percents(challenger)).to contain_exactly(20, 20, 10)
    end

    it 'offers no director sale when every other player is bankrupt' do
      give(director, 'KEG_0', 'KEG_1')
      (game.players - [director]).each { |player| player.bankrupt = true }

      expect(offered_bundles.map(&:percent)).to eq([10])
    end
  end
end
