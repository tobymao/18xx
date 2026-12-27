# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE zone borders' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:zones_by_hex) do
    zones = Engine::Game::G18OE::Game::NATIONAL_REGION_HEXES.merge(
      Engine::Game::G18OE::Map::BALKAN_REGION_HEXES
    )
    zones.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(zone, hexes), by_hex|
      hexes.each { |hex| by_hex[hex] << zone }
    end
  end

  it 'lists every hex cut by a province partition in every zone it touches' do
    cut = game.hexes.select { |hex| hex.tile.partitions.any? { |partition| partition.type == :province } }

    cut.each do |hex|
      zones = zones_by_hex[hex.id]
      y60_against_unzoned_montenegro = hex.id == 'Y60' && zones == ['AH'] && zones_by_hex['Z61'].empty?
      next if zones.empty? || y60_against_unzoned_montenegro

      expect(zones.size).to be >= 2, "#{hex.id} is listed only in #{zones}"
    end
  end

  it 'puts the nine cut hexes in their exact zones' do
    expected = {
      'W68' => %w[AH BRS],
      'U78' => %w[BRS RU],
      'T47' => %w[AH IT],
      'U44' => %w[AH IT],
      'U46' => %w[AH IT],
      'P57' => %w[AH PHS],
      'P59' => %w[AH PHS],
      'R75' => %w[BRS RU],
      'S74' => %w[AH BRS],
    }

    expect(expected.keys.to_h { |hex| [hex, zones_by_hex[hex].sort] }).to eq(expected)
  end

  it 'keeps Galatz a Bulgaria/Romania/Serbia town although its hex is also Russian' do
    hex = game.hex_by_id('U78')

    expect(hex.tile.towns.size).to eq(1)
    expect(game.region_for_hex(hex)).to eq('BRS')
    expect(game.hex_within_national_region?(game.corporation_by_id('MKV'), hex)).to be(true)
    expect(game.national_zone_hexes(game.corporation_by_id('MKV')).map(&:id)).not_to include('U78')
  end
end
