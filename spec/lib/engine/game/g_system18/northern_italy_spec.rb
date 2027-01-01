# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 'Northern Italy map' do
    let(:game) { described_class.new(%w[P1 P2 P3 P4], optional_rules: [:map_Northern_Italy], seed: 1) }
    let(:player) { game.players.first }
    let(:director) { game.players[1] }
    let(:corporation) { game.corporation_by_id('PHX') }

    def transfer_shares(to_player, count)
      count.times do
        share = corporation.shares.find { |s| !s.president && s.owner == corporation }
        game.share_pool.transfer_shares(share.to_bundle, to_player, allow_president_change: false)
      end
    end

    def prepare_bankruptcy(with_director: false)
      charter = game.companies.find { |c| c.sym == corporation.name }
      charter.owner = player
      player.companies << charter
      game.instance_variable_set(:@round, game.stock_round)
      game.round.setup
      share_price = game.stock_market.par_prices.find { |price| price.price == 65 }
      game.process_action(Engine::Action::Par.new(player, corporation: corporation, share_price: share_price)).maybe_raise!
      transfer_shares(player, with_director ? 3 : 4)
      transfer_shares(director, 3) if with_director
      player.spend(player.cash, game.bank) if player.cash.positive?
      until game.round.is_a?(Engine::Game::GSystem18::Round::Operating)
        game.process_action(Engine::Action::Pass.new(game.current_entity)).maybe_raise!
      end
      game.depot.trains.select { |train| train.price < 450 }.each { |train| game.depot.forget_train(train) }
      game.phase.next! until game.phase.name == 'D'
      hex = game.hex_by_id('D5')
      tile = game.tiles.find { |t| t.name == '6' }
      game.process_action(Engine::Action::LayTile.new(corporation, tile: tile, hex: hex, rotation: 0)).maybe_raise!
      game.process_action(Engine::Action::Pass.new(corporation)).maybe_raise!
      corporation.spend(corporation.cash, game.bank) if corporation.cash.positive?
      game.process_action(Engine::Action::Bankrupt.new(corporation)).maybe_raise!
    end

    it 'puts a directorless company into receivership with the bankrupt player cash' do
      prepare_bankruptcy

      expect(corporation).not_to be_closed
      expect(corporation).to be_receivership
      expect(corporation.owner).to eq(game.share_pool)
      expect(corporation.trains.map(&:name)).to eq(['5'])
      expect(corporation.cash).to eq(50)
      expect(corporation.tokens.first.hex.id).to eq('C4')
      expect(player.bankrupt).to be(true)
      expect(game.cert_limit).to eq(10)
    end

    it 'transfers the bankrupt assets when another player becomes director' do
      prepare_bankruptcy(with_director: true)

      expect(corporation.owner).to eq(director)
      expect(corporation).not_to be_receivership
      expect(corporation.cash).to eq(430)

      train = game.depot.min_depot_train
      game.process_action(Engine::Action::BuyTrain.new(corporation, train: train, price: 450)).maybe_raise!
      expect(corporation.cash).to eq(0)
      expect(director.cash).to eq(220)
    end

    it 'offers no tiles for a red off-board hex' do
      red_tile = game.hex_by_id('F9').tile

      expect(game.tiles.select { |tile| game.upgrades_to?(red_tile, tile) }).to be_empty
    end
  end
end
