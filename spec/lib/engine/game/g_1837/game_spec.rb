# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1837::Game do
  describe '231580' do
    it 'offers upgrades for a tile whose track reaches the removed Italian border' do
      game = fixture_at_action(635, clear_cache: true)
      j10 = game.hex_by_id('J10')
      tile = game.tiles.find { |t| t.name == '8' }
      tile.rotate!(4)
      j10.lay(tile)
      game.graph.clear_graph_for_all
      step = game.round.active_step
      sd = game.corporation_by_id('SD')

      expect(step.upgradeable_tiles(sd, j10).map(&:name)).to include('23')
    end
  end

  describe '1837_game_end_bank' do
    it 'names the operating round that follows the exchange round' do
      game = fixture_at_action(821)

      expect(game.round).to be_a(Engine::Game::G1837::Round::Exchange)
      expect(game.round_description('Exchange')).to eq('Exchange Round before Operating Round 8.2')
    end

    it 'names the stock round that follows the exchange round' do
      game = fixture_at_action(875)

      expect(game.round).to be_a(Engine::Game::G1837::Round::Exchange)
      expect(game.round_description('Exchange')).to eq('Exchange Round before Stock Round 9')
    end
  end
end
