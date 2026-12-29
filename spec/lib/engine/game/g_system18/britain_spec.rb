# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 'Britain map' do
    let(:game) { described_class.new(%w[a b c], optional_rules: [:map_Britain]) }
    let(:corporation) { game.corporation_by_id('KKN') }

    def raw_lay(hex_id, tile_name, rotation)
      hex = game.hex_by_id(hex_id)
      tile = game.tiles.find { |t| t.name == tile_name }
      tile.rotate!(rotation)
      game.update_tile_lists(tile, hex.tile)
      hex.lay(tile)
      game.clear_graph
      tile
    end

    def start_operating_round
      share_price = game.stock_market.par_prices.find { |p| p.price == 65 }
      game.par_corporation(corporation, share_price)
      corporation.ipoed = true
      corporation.owner = game.players.first
      corporation.floated = true
      corporation.share_price = share_price
      game.bank.spend(1000, corporation)
      game.phase.next!
      game.instance_variable_set(:@round, game.send(:operating_round, 1))
      game.round.setup
    end

    def upgrade_hex(hex_id)
      hex = game.hex_by_id(hex_id)
      tile = game.round.active_step.upgradeable_tiles(corporation, hex).first
      game.process_action(Engine::Action::LayTile.new(corporation, tile: tile, hex: hex, rotation: tile.rotation))
        .maybe_raise!
      hex
    end

    it 'does not offer the replaced yellow tile when its type has not run out' do
      raw_lay('B5', '7', 3)
      raw_lay('B7', '8', 5)
      start_operating_round

      upgrade_hex('B7')

      expect(game.round.active_step).not_to be_a(Engine::Game::GSystem18::Step::Track)
      expect(game.round.actions_for(corporation)).not_to include('lay_tile')
    end

    it 'offers and accepts the replaced yellow tile when its type has run out' do
      raw_lay('B5', '7', 3)
      raw_lay('B7', '7', 0)
      start_operating_round
      old_tile_id = game.hex_by_id('B7').tile.id

      upgrade_hex('B7')

      expect(game.round.active_step).to be_a(Engine::Game::GSystem18::Step::Track)
      expect(game.round.actions_for(corporation)).to include('lay_tile')
      hex = game.hex_by_id('C6')
      tile = game.round.active_step.upgradeable_tiles(corporation, hex).find { |t| t.name == '7' }
      expect(tile).not_to be_nil

      game.process_action(Engine::Action::LayTile.new(corporation, tile: tile, hex: hex, rotation: tile.rotation))
        .maybe_raise!

      expect(hex.tile.name).to eq('7')
      expect(hex.tile.id).to eq(old_tile_id)
    end

    it 'refuses a different yellow tile after a run-out upgrade' do
      raw_lay('B5', '7', 3)
      raw_lay('B7', '7', 0)
      start_operating_round

      upgrade_hex('B7')

      hex = game.hex_by_id('C6')
      tile = game.round.active_step.upgradeable_tiles(corporation, hex).find { |t| t.name == '8' }
      expect do
        game.process_action(Engine::Action::LayTile.new(corporation, tile: tile, hex: hex, rotation: tile.rotation))
          .maybe_raise!
      end.to raise_error(Engine::GameError, 'Must lay yellow tile just replaced')
    end
  end
end
