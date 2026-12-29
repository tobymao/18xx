# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18PA::Game, 'Fall River ferry' do
    let(:game) { described_class.new(%w[A B C], id: 1) }
    let(:minor) { game.minor_by_id('5') }
    let(:ferry) { game.hex_by_id('H23') }
    let(:providence) { game.hex_by_id('F27').tile.cities.first }

    def track_step
      game.operating_round(1).steps.grep(Game::G18PA::Step::Track).first
    end

    def lay(entity, hex, name, rotation)
      tile = game.tiles.find { |candidate| candidate.name == name }
      Action::LayTile.new(entity, hex: hex, tile: tile, rotation: rotation)
    end

    def build_ferry
      game.after_buy_company(game.players.first, game.company_by_id('P5'), 110)
      track_step.process_lay_tile(lay(minor, game.hex_by_id('H21'), '4', 1))
      step = track_step
      expect(step.upgradeable_tiles(minor, ferry).map(&:name)).to eq(['9'])
      step.process_lay_tile(lay(minor, ferry, '9', 1))
    end

    it 'opens through private 5 construction, scores both shores, and closes on the first 5 train' do
      expect(game.graph.connected_nodes(minor)).not_to have_key(providence)
      build_ferry
      expect(game).to be_ferry_open
      expect(game.graph.connected_nodes(minor)).to have_key(providence)

      route = Route.new(game, game.phase, minor.trains.first,
                        connection_hexes: [%w[H19 H21], %w[H21 H23 H25], %w[H25 G26 F27]])
      route.routes = [route]
      expect(route.revenue).to eq(80)
      game.phase.next!
      expect(game.hex_by_id('H25').tile.towns.first.route_revenue(game.phase, minor.trains.first)).to eq(10)

      tile_count = game.tiles.count { |tile| tile.name == '9' }
      game.phase.next!
      train = game.depot.upcoming.find { |t| t.name == '5' }
      game.phase.buying_train!(game.corporation_by_id('PRR'), train, game.depot)
      expect(game.phase.name).to eq('5')
      expect(game).not_to be_ferry_open
      expect(ferry.tile.color).to eq(:white)
      expect(game.tiles.count { |tile| tile.name == '9' }).to eq(tile_count)
      expect(game.graph.connected_nodes(minor)).not_to have_key(providence)
    end

    it 'rejects other builders, other tiles, and construction in phase 5' do
      company = game.corporation_by_id('PRR')
      step = track_step
      expect(step.available_hex(company, ferry)).to be_nil
      expect { step.process_lay_tile(lay(company, ferry, '9', 1)) }.to raise_error(GameError, /Only private company 5/)
      expect { step.process_lay_tile(lay(minor, ferry, '8', 1)) }.to raise_error(GameError, /Only private company 5/)

      3.times { game.phase.next! }
      expect(step.available_hex(minor, ferry)).to be_nil
      expect { step.process_lay_tile(lay(minor, ferry, '9', 1)) }.to raise_error(GameError, /Only private company 5/)
    end

    it 'rejects a route that terminates at the ferry instead of reaching Providence' do
      build_ferry
      route = Route.new(game, game.phase, minor.trains.first,
                        connection_hexes: [%w[H19 H21], %w[H21 H23 H25]])
      route.routes = [route]
      expect { game.check_other(route) }.to raise_error(GameError, /include Islip and Providence/)
    end
  end
end
