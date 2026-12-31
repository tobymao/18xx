# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

module Engine
  module Game
    module G18Cuba
      describe Step::IssueShares do
        include G18CubaSpecHelpers

        let(:game) { Engine::Game::G18Cuba::Game.new(%w[a b c]) }
        let(:ms) { game.corporation_by_id('MS') }

        before do
          float_major!(ms)
          pass_until(G18Cuba::Step::Track)
          trade(Action::SellShares, game.issuable_shares(ms))
        end

        def pass_until(step)
          act(Action::Pass) until game.current_entity == ms && game.round.active_step.is_a?(step)
        end

        def trade(klass, bundles)
          bundle = bundles.first
          act(klass, ms, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent)
        end

        def trade_actions
          game.round.actions_for(ms) & %w[buy_shares sell_shares]
        end

        def start_next_turn_with_train
          pass_until(G18Cuba::Step::BuyTrain)
          train = game.round.active_step.buyable_trains(ms).find { |t| t.name == '2' }
          act(Action::BuyTrain, ms, train: train, price: train.price, variant: train.name)
          act(Action::Pass) while game.current_entity == ms
          pass_until(G18Cuba::Step::Track)
        end

        it 'issues one share per turn at the current price and then lowers the price' do
          expect(ms.share_price.price).to eq(95)
          expect(trade_actions).to be_empty

          start_next_turn_with_train

          expect { trade(Action::SellShares, game.issuable_shares(ms)) }.to change(ms, :cash).by(85)
          expect(ms.share_price.price).to eq(80)
          expect(game.share_pool.percent_of(ms)).to eq(20)
        end

        it 'redeems one share per turn at an unchanged price once the major owns a train' do
          expect(game.redeemable_shares(ms)).to be_empty

          start_next_turn_with_train

          expect { trade(Action::BuyShares, game.redeemable_shares(ms)) }.to change(ms, :cash).by(-85)
          expect(ms.share_price.price).to eq(85)
          expect(trade_actions).to be_empty
        end

        it 'offers both actions until the trains have run' do
          start_next_turn_with_train
          tile = game.tiles.find { |t| t.name == '57' }
          act(Action::LayTile, ms, tile: tile, hex: game.hex_by_id('B9'), rotation: 2)
          pass_until(G18Cuba::Step::Route)
          expect(trade_actions).to contain_exactly('buy_shares', 'sell_shares')

          act(Action::RunRoutes, ms, routes: [])

          expect(trade_actions).to be_empty
        end
      end
    end
  end
end
