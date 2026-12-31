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
      move(director, %w[KEG_0 KEG_3])
      move(challenger, %w[KEG_2])
      keg.owner = director
      act_as(director)
    end

    def move(entity, share_ids)
      share_ids.each { |id| game.share_by_id(id).transfer(entity) }
    end

    def act_as(entity)
      game.round.instance_variable_set(:@entity_index, game.round.entities.index(entity))
      game.round.clear_cache!
    end

    def sell(entity, bundle)
      game.process_action(Action::SellShares.new(entity, shares: bundle.shares, percent: bundle.percent))
    end

    def offered_percents
      game.sellable_bundles(director, keg).map(&:percent)
    end

    def holdings(entity)
      entity.shares_of(keg).sum(&:percent)
    end

    def share_holders_match_certificates?
      (game.players + [game.share_pool, keg]).all? { |entity| keg.share_holders[entity] == holdings(entity) }
    end

    it 'does not offer or allow a 30% director sale the new director cannot make change for' do
      expect(offered_percents).to contain_exactly(20, 40)

      bundle = ShareBundle.new([game.share_by_id('KEG_3'), game.share_by_id('KEG_0')], 30)
      expect { sell(director, bundle).maybe_raise! }.to raise_error(GameError)

      expect(keg.owner).to eq(director)
      expect(director.cash).to eq(600)
      expect(director.shares_of(keg).map(&:percent)).to contain_exactly(20, 20)
      expect(share_holders_match_certificates?).to be(true)
    end

    it 'settles a 30% director sale in 10% certificates when the new director holds two 10% certificates' do
      move(keg, %w[KEG_2])
      move(challenger, %w[KEG_1 KEG_4])

      expect(offered_percents).to contain_exactly(20, 30, 40)

      bundle = game.sellable_bundles(director, keg).find { |candidate| candidate.percent == 30 }
      sell(director, bundle)

      expect(game.exception).to be_nil
      expect(keg.owner).to eq(challenger)
      expect(director.cash).to eq(600 + 180)
      expect(director.shares_of(keg).map(&:percent)).to eq([10])
      expect(challenger.shares_of(keg).map(&:percent)).to eq([20])
      expect(game.share_pool.shares_of(keg).map(&:percent)).to contain_exactly(20, 10)
      expect(share_holders_match_certificates?).to be(true)
      expect(game.shares_for_corporation(keg).sum(&:percent)).to eq(100)
    end

    it 'offers a 10% director sale only when the new director holds two 10% certificates' do
      move(keg, %w[KEG_3])
      expect(offered_percents).to eq([20])

      move(keg, %w[KEG_2])
      move(challenger, %w[KEG_1 KEG_4])
      expect(offered_percents).to contain_exactly(10, 20)

      bundle = game.sellable_bundles(director, keg).find { |candidate| candidate.percent == 10 }
      sell(director, bundle)

      expect(game.exception).to be_nil
      expect(keg.owner).to eq(challenger)
      expect(director.cash).to eq(600 + 60)
      expect(director.shares_of(keg).map(&:percent)).to eq([10])
      expect(challenger.shares_of(keg).map(&:percent)).to eq([20])
      expect(game.share_pool.shares_of(keg).map(&:percent)).to eq([10])
      expect(share_holders_match_certificates?).to be(true)
      expect(game.shares_for_corporation(keg).sum(&:percent)).to eq(100)
    end

    it 'does not use bank pool certificates to make change for a single 20% certificate' do
      move(game.share_pool, %w[KEG_1])

      expect(offered_percents).to contain_exactly(20, 40)
    end

    it 'checks change for the new director chosen among tied holders' do
      third = game.players[2]
      move(third, %w[KEG_1 KEG_4])

      expect(offered_percents).to contain_exactly(20, 30, 40)

      bundle = game.sellable_bundles(director, keg).find { |candidate| candidate.percent == 30 }
      sell(director, bundle)

      expect(game.exception).to be_nil
      expect(keg.owner).to eq(third)
      expect(director.shares_of(keg).map(&:percent)).to eq([10])
      expect(third.shares_of(keg).map(&:percent)).to eq([20])
      expect(share_holders_match_certificates?).to be(true)
    end
  end
end
