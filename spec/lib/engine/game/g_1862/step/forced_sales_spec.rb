# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1862::Game do
  describe '1862_game_end_bank' do
    let(:game) { fixture_at_action(100) }
    let(:player) { game.current_entity }
    let(:corporation) { game.corporation_by_id('E&H') }
    let(:step) { game.round.steps.find { |s| s.is_a?(Engine::Game::G1862::Step::ForcedSales) } }
    let(:bundle) { game.bundles_for_corporation(player, corporation).reject(&:presidents_share).min_by(&:percent) }

    def mark_all_holdings_bought_this_round
      game.corporations.each { |c| game.round.players_bought[player][c] = player.percent_of(c) }
    end

    it 'allows selling shares held since before the stock round' do
      expect(step.can_sell?(player, bundle)).to be(true)
      expect(game.can_sell_any_shares?(player)).to be(true)
    end

    it 'does not allow selling shares bought in the current stock round' do
      game.round.players_bought[player][corporation] = player.percent_of(corporation)

      expect(step.can_sell?(player, bundle)).to be(false)
    end

    it 'has nothing sellable when every share was bought in the current stock round' do
      mark_all_holdings_bought_this_round

      expect(game.can_sell_any_shares?(player)).to be(false)
    end

    it 'only liquidates whole certificates covered by the shares held before the stock round' do
      game.round.players_bought[player][corporation] = 20

      sellable = game.shares_sellable_for_fine(player, corporation)

      expect(sellable.map(&:percent)).to eq([10, 10, 10])
      expect(sellable.none?(&:president)).to be(true)
    end
  end
end
