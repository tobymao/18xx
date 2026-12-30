# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C D], seed: 105_100) }

  it 'provides the printed tile supply, including the park and military base' do
    expect(game.tiles.map(&:color).tally).to eq(yellow: 25, green: 28, brown: 18, gray: 7, black: 1)
  end
end
