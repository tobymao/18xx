# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Hiawatha::Game do
  it 'does not carry the JLBC home hex over to other games' do
    hexes = %w[D2 G7].map do |hex_id|
      game = described_class.new(%w[a b c])
      corporation = game.corporations.first
      game.hex_by_id(hex_id).tile.cities.first.place_token(corporation, corporation.next_token)
      game.assign_jlbc_home_hex(game.jlbc, corporation)
      game.jlbc.all_abilities.first.hexes
    end

    expect(hexes).to eq([['D2'], ['G7']])
  end
end
