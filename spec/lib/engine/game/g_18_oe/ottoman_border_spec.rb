# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE Ottoman Empire zone border' do
  include G18OESpecHelpers

  let(:game) { new_game }

  def zone_edges(game, hex_id)
    game.hex_by_id(hex_id).tile.borders.select { |border| border.type == :province }.map(&:edge).sort
  end

  def zone_cuts(game, hex_id)
    game.hex_by_id(hex_id).tile.partitions.select { |partition| partition.type == :province }
        .map { |partition| [partition.a, partition.b, partition.length] }
  end

  it 'follows the hex edges from the Adriatic to the Black Sea' do
    expected = {
      'Z61' => [3, 4, 5],
      'Z63' => [1, 2, 3],
      'Y64' => [0],
      'Z69' => [0, 5],
      'AA68' => [3],
      'AA70' => [2, 3],
      'Z71' => [0, 5],
      'AA72' => [2],
      'Y76' => [5],
      'Z77' => [2, 3],
      'Y78' => [0, 5],
      'Z79' => [2],
    }

    expect(expected.keys.to_h { |hex| [hex, zone_edges(game, hex)] }).to eq(expected)
  end

  it 'cuts through the hexes shared with Bulgaria/Romania/Serbia' do
    expected = {
      'Z65' => [[2, 5, 0.5], [4, 1, 0.5]],
      'Z67' => [[2, 5, nil]],
      'Z73' => [[1, 4, 0.5], [5, 2, 0.5]],
      'Z75' => [[1, 4, nil]],
    }

    expect(expected.keys.to_h { |hex| [hex, zone_cuts(game, hex)] }).to eq(expected)
  end

  it 'keeps the town and terrain of the hexes it touches' do
    costs = %w[Z61 Z63 Y64 Z65 Z67 Z69 AA68 Z71 AA72 Z73 Z75 Z77 Y78].to_h do |hex|
      [hex, game.hex_by_id(hex).tile.upgrades.sum(&:cost)]
    end

    expect(costs).to eq('Z61' => 45, 'Z63' => 30, 'Y64' => 45, 'Z65' => 45, 'Z67' => 60, 'Z69' => 30, 'AA68' => 30,
                        'Z71' => 45, 'AA72' => 45, 'Z73' => 30, 'Z75' => 30, 'Z77' => 30, 'Y78' => 30)
    expect(%w[Y64 Z73].map { |hex| game.hex_by_id(hex).tile.towns.size }).to eq([1, 1])
    expect(game.hex_by_id('AA62').tile.cities.size).to eq(1)
  end
end
