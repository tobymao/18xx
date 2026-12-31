# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1837::Game do
  describe 'start packet auction' do
    it 'lets a player who passed before an auction bid in it' do
      game = Engine::Game::G1837::Game.new(%w[a b c], seed: 1)
      a, b, c = game.players
      kk1 = game.company_by_id('KK1')
      kk2 = game.company_by_id('KK2')
      kk3 = game.company_by_id('KK3')

      game.process_action(Engine::Action::Bid.new(a, company: kk1, price: 60))
      game.process_action(Engine::Action::Pass.new(b))
      game.process_action(Engine::Action::Pass.new(c))
      game.process_action(Engine::Action::Bid.new(b, company: kk2, price: 730))
      game.process_action(Engine::Action::Pass.new(c))
      game.process_action(Engine::Action::Bid.new(a, company: kk3, price: a.cash))

      expect(game.round.current_entity).to eq(c)
      expect(game.round.active_step.actions(c)).to eq(%w[bid pass])

      game.process_action(Engine::Action::Pass.new(c))

      expect(game.log.map(&:message)).to include("a wins the auction for #{kk3.name} with a bid of 670K")
      expect(a.cash).to eq(0)
    end
  end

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
