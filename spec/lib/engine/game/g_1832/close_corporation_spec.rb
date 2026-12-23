# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:par_price) { game.stock_market.par_prices.find { |p| p.price == 100 } }
    let(:acl) { game.corporation_by_id('ACL') }
    let(:cg) { game.corporation_by_id('CG') }

    def lay(hex, tile_id, edge)
      tile = game.tile_by_id(tile_id)
      tile.rotate!(edge % 3)
      hex.lay(tile)
    end

    def reachable_hexes(corporation)
      game.graph_for_entity(corporation).connected_hexes(corporation).keys.map(&:id)
    end

    describe 'closing a corporation whose token blocks another corporation' do
      let(:g17) { game.hex_by_id('G17') }
      let(:h16) { game.hex_by_id('H16') }
      let(:edge) { g17.neighbors.find { |_, hex| hex == h16 }.first }
      let(:beyond) { h16.neighbors[edge] }

      before do
        [acl, cg].each do |corporation|
          game.par_corporation(corporation, par_price)
          corporation.ipoed = true
          game.place_home_token(corporation)
        end

        lay(g17, '57-0', edge)
        lay(h16, '57-1', edge)
        lay(beyond, '9-0', edge)
        game.clear_graph
      end

      it 'is held back by the token while the corporation is open' do
        expect(reachable_hexes(acl)).to include('G17', 'H16')
        expect(reachable_hexes(acl)).not_to include(beyond.id)
      end

      it 'lets the other corporation reach past the freed city once it closes' do
        expect(reachable_hexes(acl)).not_to include(beyond.id)

        game.close_corporation(cg)

        expect(cg).to be_closed
        expect(reachable_hexes(acl)).to include(beyond.id)
      end
    end
  end
end
