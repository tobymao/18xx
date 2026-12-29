# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE red zone labels' do
  include G18OESpecHelpers

  let(:game) { new_game }

  it 'marks exactly the red zone metropolises with an M (§9.1, §11.5)' do
    labelled = game.hexes.select { |hex| hex.tile.color == :red && hex.tile.label.to_s == 'M' }

    expect(labelled.map(&:id)).to match_array(%w[A56 B41 F87])
    expect(labelled).to all(satisfy { |hex| game.metropolis_hex?(hex) })
  end

  it 'leaves no other red zone metropolis unmarked' do
    metropolises = game.hexes.select { |hex| hex.tile.color == :red && game.metropolis_hex?(hex) }

    expect(metropolises.map { |hex| hex.tile.label.to_s }.uniq).to eq(['M'])
  end
end
