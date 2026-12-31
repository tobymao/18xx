# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1860::Game do
    let(:game) { Game::G1860::Game.new(%w[a b c]) }

    def game_end_check
      game.send(:game_end_check)
    end

    describe 'game end reason' do
      it 'keeps max stock value as the reason when nationalization completes afterwards' do
        allow(game).to receive(:game_end_check_stock_market?).and_return(true)
        game_end_check

        allow(game).to receive(:game_end_check_nationalization?).and_return(true)

        expect(game_end_check).to eq(%i[stock_market current_or])
      end

      it 'uses nationalization as the reason when it completes first' do
        allow(game).to receive(:game_end_check_nationalization?).and_return(true)

        expect(game_end_check).to eq(%i[nationalization current_or])
      end
    end
  end
end
