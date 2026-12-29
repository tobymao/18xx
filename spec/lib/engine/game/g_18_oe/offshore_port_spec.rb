# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE offshore port access (§11.3.6)' do
  include G18OESpecHelpers

  let(:game) { new_game }

  def offshore_port_hexes
    game.ports.values.filter_map { |exits| exits.dig(:offshore, :hex) }.map { |id| game.hex_by_id(id) }
  end

  def land_sides_towards(hexes)
    game.hexes.reject { |hex| hex.tile.color == :blue }.flat_map do |hex|
      hex.neighbors.select { |_, neighbor| hexes.include?(neighbor) }.map { |edge, neighbor| "#{hex.id}:#{edge}->#{neighbor.id}" }
    end
  end

  it 'leaves no land hex side usable towards an offshore port access (§11.1.7)' do
    expect(land_sides_towards(offshore_port_hexes)).to be_empty
  end

  it 'does not let track on M34 run into the London offshore port access on M32' do
    expect(game.hex_by_id('M34').neighbors.values.map(&:id)).not_to include('M32')
  end

  it 'does not let track on AB71 run into the Constantinople offshore port access on AB73' do
    expect(game.hex_by_id('AB71').neighbors.values.map(&:id)).not_to include('AB73')
  end

  it 'points every offshore port arrow at an adjacent sea hex' do
    edge_by_angle = { 0 => 4, 60 => 3, 120 => 2, 180 => 1, 240 => 0, 300 => 5 }
    arrows = game.hexes.flat_map do |hex|
      hex.tile.icons.select { |icon| icon.name.start_with?('offshore_arrow') }
        .map { |icon| [hex, edge_by_angle[icon.name.split('_').last.to_i]] }
    end
    facing = arrows.map { |hex, edge| hex.all_neighbors[edge]&.tile&.color }

    expect(arrows.size).to eq(12)
    expect(facing).to all(eq(:blue))
  end

  it 'points the London port arrow at the open sea on L33' do
    expect(game.hex_by_id('M32').tile.icons.map { |icon| [icon.name, icon.loc] }).to include(%w[offshore_arrow_60 e3])
  end

  it 'points the Constantinople port arrow at the sea on AB75' do
    expect(game.hex_by_id('AB73').tile.icons.map { |icon| [icon.name, icon.loc] }).to include(%w[offshore_arrow_0 e4])
  end

  it 'points the Edinburgh port arrow at F31, away from its ferry line to G32' do
    expect(game.hex_by_id('G30').tile.icons.map { |icon| [icon.name, icon.loc] }).to include(%w[offshore_arrow_60 e3])
  end

  it 'draws the Christiania port arrow below the location name, pointing at F45' do
    expect(game.hex_by_id('E46').tile.icons.map { |icon| [icon.name, icon.loc] }).to include(%w[offshore_arrow_240 5.5])
  end
end
