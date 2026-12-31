# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1888::Game do
  let(:game) { described_class.new(%w[a b c], optional_rules: [:north]) }
  let(:hex) { game.hex_by_id('C5') }

  describe '#subsidy_for' do
    def lay(tile_name)
      hex.lay(game.tiles.find { |tile| tile.name == tile_name })
    end

    it 'pays for a stop at the mine tile' do
      lay('L41')

      expect(game.subsidy_for(nil, hex.tile.towns)).to eq(40)
    end

    it 'pays nothing for a normal tile on the mine hex, and leaves the tile as it was' do
      lay('58')

      expect(game.subsidy_for(nil, hex.tile.towns)).to eq(0)
      expect(hex.tile.name).to eq('58')
    end
  end
end
