# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1862::Game do
  it 'only upgrades to a town variant while a copy of its plain tile is left' do
    game = described_class.new(%w[a b c], seed: 1)
    green = game.tile_by_id('20_1-0')
    brown = game.tile_by_id('798_1-0')
    expect(game.upgrades_to?(green, brown)).to be(true)

    game.tiles.reject! { |t| t.name == '798' }
    expect(game.upgrades_to?(green, brown)).to be(false)
  end
end
