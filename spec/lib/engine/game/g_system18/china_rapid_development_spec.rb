# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 'China Rapid Development map' do
    let(:game) { described_class.new(%w[a b c], optional_rules: [:map_China_Rapid_Development]) }

    it 'keeps the home tile reservation when resetting a company that has not operated' do
      game.close_corporation_with_reset(game.corporation_by_id('DGN'))

      expect(game.hex_by_id('D4').tile.reservations).to eq([game.corporation_by_id('DGN')])
    end
  end
end
