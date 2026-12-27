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
      next if zones_by_hex[hex.id].empty? || hex.id == 'Y60'

      expect(zones_by_hex[hex.id].size).to be >= 2, "#{hex.id} is listed only in #{zones_by_hex[hex.id]}"
    end

    expect(zones_by_hex['W68']).to contain_exactly('AH', 'BRS')
  end

  it 'keeps Galatz a Bulgaria/Romania/Serbia town although its hex is also Russian' do
    hex = game.hex_by_id('U78')

    expect(hex.tile.towns.size).to eq(1)
    expect(game.region_for_hex(hex)).to eq('BRS')
    expect(game.hex_within_national_region?(game.corporation_by_id('MKV'), hex)).to be(true)
    expect(game.national_zone_hexes(game.corporation_by_id('MKV')).map(&:id)).not_to include('U78')
  end
end
