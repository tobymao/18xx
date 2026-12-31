# frozen_string_literal: true

require 'spec_helper'
require_relative 'system_context'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }

    include_context 'with 1832 system helpers'

    def price_cell(position)
      return game.stock_market.market.dig(*position) if position.is_a?(Array)

      game.stock_market.market.flatten.compact.find { |cell| cell.price == position }
    end

    def form_system(acl_position, salr_position)
      game.send(:next_round!)
      game.instance_variable_set(:@turn, 2)
      par = game.stock_market.par_prices.find { |p| p.price == 100 }
      [acl, salr].each do |corp|
        game.par_corporation(corp, par)
        corp.ipoed = true
      end
      give(player_a, [acl.presidents_share])
      give(player_a, [salr.presidents_share])
      acl.share_price = price_cell(acl_position)
      salr.share_price = price_cell(salr_position)
      game.perform_system_formation(acl, salr, system)
    end

    describe 'the price a system starts at' do
      [
        [100, 100, 100, 100],
        [50, 72, 60, 60],
        [40, 82, 60, 60],
        [10, 20, 20, 20],
        [72, 82, 76, 76],
        [100, 120, 110, 110],
        [110, 120, 120, 120],
        [140, 160, 160, 160],
        [76, 82, 82, 82],
        [225, 250, 250, 250],
        [250, 300, 275, 275],
        [275, 300, 300, 275],
        [300, 400, 350, 275],
        [325, 350, 350, 275],
        [400, 400, 400, 275],
      ].each do |acl_price, salr_price, share_price, par_price|
        it "is #{share_price} with par #{par_price} when the components are at #{acl_price} and #{salr_price}" do
          form_system(acl_price, salr_price)

          expect(system.share_price.price).to eq(share_price)
          expect(system.par_price.price).to eq(par_price)
        end
      end

      it 'puts the share price token on the stock market' do
        form_system(50, 72)

        expect(system.share_price.corporations).to include(system)
      end

      it 'is the same whichever component initiates' do
        form_system(400, 300)

        expect(system.share_price.price).to eq(350)
      end
    end

    describe 'where the system\'s token is placed' do
      {
        'slides down the diagonal to just above the soft ledge' => [[0, 6], [0, 6], [4, 10]],
        'does so for $60 too' => [[1, 0], [1, 0], [7, 6]],
        'stays put when it is already just above the soft ledge' => [[4, 10], [4, 10], [4, 10]],
        'stays put on the soft ledge row when a component is below the ledge' => [[8, 7], [8, 7], [8, 7]],
        'slides to the bottom edge when it starts below the soft ledge' => [[2, 16], [2, 16], [3, 17]],
        'rounds to a price on the market before sliding' => [[0, 15], [0, 20], [1, 19]],
        'starts on the row of the component furthest to the left' => [[8, 7], [1, 0], [7, 6]],
        'starts on the row of the leftmost component whichever initiates' => [[1, 0], [8, 7], [7, 6]],
        'uses the nearest row with the price when the leftmost component\'s row has none' => [[9, 6], [3, 9], [6, 9]],
      }.each do |description, (acl_position, salr_position, expected)|
        it description do
          form_system(acl_position, salr_position)

          expect(system.share_price.coordinates).to eq(expected)
          expect(system.share_price.corporations).to include(system)
        end
      end
    end

    describe 'taking over a system' do
      it 'pays the system\'s par for its treasury shares and the market price for the rest' do
        form_system(300, 400)

        treasury = system.shares.select { |share| share.owner == system }
        held = (game.players + [game.share_pool]).flat_map { |holder| holder.shares_of(system) }
        expected = treasury.sum { |share| (share.percent.to_f / 10 * 275).round } +
                   held.sum { |share| (share.percent.to_f / 10 * 350).round }

        expect(game.takeover_cost(system)).to eq(expected)
      end
    end
  end
end
