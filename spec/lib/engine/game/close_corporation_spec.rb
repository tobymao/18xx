# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::Base do
    describe '#close_corporation' do
      let(:game) { Game::G1870::Game.new(%w[a b c]) }
      let(:par_price) { game.stock_market.par_prices.find { |p| p.price == 100 } }
      let(:atsf) { game.corporation_by_id('ATSF') }
      let(:mkt) { game.corporation_by_id('MKT') }
      let(:b9) { game.hex_by_id('B9') }
      let(:b11) { game.hex_by_id('B11') }
      let(:b13) { game.hex_by_id('B13') }

      def lay(hex, tile_id)
        tile = game.tile_by_id(tile_id)
        tile.rotate!(1)
        hex.lay(tile)
      end

      def reachable_hexes(corporation)
        game.graph_for_entity(corporation).connected_hexes(corporation).keys.map(&:id)
      end

      before do
        [atsf, mkt].each do |corporation|
          game.par_corporation(corporation, par_price)
          corporation.ipoed = true
          game.place_home_token(corporation)
        end

        lay(b9, '57-0')
        lay(b11, '57-1')
        lay(b13, '9-0')
        game.clear_graph
      end

      it 'keeps a token from blocking another corporation while its corporation is open' do
        expect(reachable_hexes(atsf)).to include('B9', 'B11')
        expect(reachable_hexes(atsf)).not_to include('B13')
      end

      it 'frees the cities its tokens held for every other corporation without waiting for a tile or token' do
        expect(reachable_hexes(atsf)).not_to include('B13')

        game.close_corporation(mkt)

        expect(mkt).to be_closed
        expect(reachable_hexes(atsf)).to include('B13')
      end
    end
  end
end
