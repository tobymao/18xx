# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 221_982 do
    it 'issues emergency shares in one block and drops the price one space' do
      game = fixture_at_action(243, clear_cache: true)
      spx = game.corporation_by_id('SPX')
      step = game.round.active_step

      expect(step.issuable_shares(spx).map(&:num_shares)).to eq([4])

      bundle = step.issuable_shares(spx).first
      game.process_action(
        Engine::Action::SellShares.new(spx, shares: bundle.shares, share_price: bundle.share_price)
      ).maybe_raise!

      expect(spx.share_price.price).to eq(100)
      expect(step.issuable_shares(spx)).to be_empty
    end

    it 'rejects issuing emergency shares in more than one block' do
      game = fixture_at_action(243, clear_cache: true)
      spx = game.corporation_by_id('SPX')
      bundle = game.bundles_for_corporation(spx, spx).find { |b| b.num_shares == 2 }

      expect do
        game.process_action(
          Engine::Action::SellShares.new(spx, shares: bundle.shares, share_price: bundle.share_price)
        ).maybe_raise!
      end.to raise_error(Engine::GameError, /cannot issue share bundle/)
      expect(spx.share_price.price).to eq(110)
    end

    it 'drops the price and resets the company in bankruptcy' do
      game = fixture_at_action(243, clear_cache: true)
      spx = game.corporation_by_id('SPX')
      player = spx.owner
      player.spend(player.cash, game.bank) if player.cash.positive?
      player.shares_by_corporation.each do |corp, shares|
        next if shares.empty? || corp == spx

        game.share_pool.transfer_shares(Engine::ShareBundle.new(shares.dup), game.share_pool, allow_president_change: false)
      end
      spx.set_cash(0, game.bank)

      game.process_action(Engine::Action::Bankrupt.new(spx)).maybe_raise!

      expect(game.log.map { |e| e.message.respond_to?(:message) ? e.message.message : e.message })
        .to include("SPX's share price moves left from F110 to F100")
      expect(game.corporation_by_id('SPX')).not_to equal(spx)
      expect(game.corporation_by_id('SPX')).not_to be_closed
      expect(game.corporation_by_id('SPX').ipoed).to be(false)
    end
  end
end
