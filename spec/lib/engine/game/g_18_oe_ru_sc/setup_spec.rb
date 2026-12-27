# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE Russia-Scandinavia scenario (PB 6.1, 6.1.2)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OERUSC::Game }
  let(:game) { new_game(%w[a b], klass: klass) }
  let(:land) { game.hexes.select { |hex| %i[white yellow].include?(hex.tile.color) }.map(&:id) }

  it 'offers the Concessions option to two and three players (PB 6.1)' do
    rule = klass.meta::OPTIONAL_RULES.find { |r| r[:sym] == :concessions }

    expect(rule[:players]).to eq([2, 3])
    expect(klass.meta::PLAYER_RANGE).to eq([2, 3])
  end

  it 'uses the Russia-Scandinavia opening packet rows (PB 6.1.2)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[RSC], %w[WS], %w[CCTC], %w[BBE], %w[E G], %w[K L]])
  end

  it 'adds the Mail Contract because Minor K is in the packet (PB 6.1.2)' do
    expect(game.company_by_id('MAIL')).not_to be_nil
  end

  it 'plays minors E, G, K, L and six regionals from Russia and Scandinavia (PB 6.1.2)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[E G K L])
    expect(regionals.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }.tally).to eq('RU' => 4, 'SC' => 2)
  end

  it 'hands out two track rights chits each for Russia and Scandinavia (PB 6.1.2)' do
    expect(game.minor_available_regions).to eq('RU' => 2, 'SC' => 2)
  end

  it 'has three Pullman cars in the depot and no Minor M (PB 6.1.2)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(3)
    expect(game.corporation_by_id('M')).to be_nil
  end

  it 'has land in the Russia, Scandinavia, Romania/Bulgaria/Serbia and Ottoman zones only (PB 6.1.2)' do
    expected = %w[RU SC].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] } +
      Engine::Game::G18OE::Map::BALKAN_REGION_HEXES.values_at('BRS', 'OTT').flatten

    expect(land - expected).to be_empty
    expect(expected - game.hexes.map(&:id)).to be_empty
  end

  it 'includes Constantinople, Bucharest, Montenegro and the Greece boundary hexes but not Athinai (PB 6.1.2)' do
    expect(land).to include('AA82', 'W74', 'Y60', 'Z61', 'AC68', 'AD65')
    expect(land).not_to include('AE72')
  end

  it 'puts red-zone tiles on Berlin and London (PB 6.1.2)' do
    expect(%w[N57 M28].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red])
    expect(%w[N57 M28].map { |id| game.location_name(id) }).to eq(%w[Berlin London])
  end

  it 'runs the Orient Express from Berlin or Sankt-Peterburg to Constantinople (PB 6.1.2)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('N57', 'C74')
    expect(game.orient_express_destination_hexes.map(&:id)).to eq(%w[AA82 AB73])
  end

  it 'draws five green patronage tiles from Russia and Scandinavia and three white from the Balkans (PB 6.1.2)' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    data = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id] }

    expect(data.map { |d| d[:group] }.tally).to eq(green: 5, white: 3)
    expect(data.select { |d| d[:group] == :green }.map { |d| d[:zone] }).to all(satisfy { |z| %w[R N].include?(z) })
    expect(data.select { |d| d[:group] == :white }.map { |d| d[:zone] }).to all(satisfy { |z| %w[B O].include?(z) })
  end

  it 'allows three North Sea and three Mediterranean port authorities, one per major (PB 6.1.2)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 3, mediterranean: 3)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(1)
  end

  it 'gives no regional track rights on Balkan hexes (PB 6.1.2)' do
    regional = game.corporations.find { |c| c.type == :regional }

    expect(game.hex_within_national_region?(regional, game.hex_by_id('W74'))).to be(false)
  end
end

describe 'G18OE Balkan zone hexes (PB 6.1.2)' do
  let(:balkan) { Engine::Game::G18OE::Map::BALKAN_REGION_HEXES }
  let(:base) { Engine::Game::G18OE::Game::NATIONAL_REGION_HEXES }

  it 'keeps the Balkan zones disjoint except for the hexes cut by a boundary' do
    shared = balkan.values.combination(2).flat_map { |a, b| a & b }

    expect(shared.sort).to eq(%w[AC68 AD65 Z65 Z67 Z73 Z75])
  end

  it 'overlaps the base national zones only on the hexes cut by a boundary' do
    overlap = balkan.values.flatten.uniq.select { |hex| base.values.any? { |hexes| hexes.include?(hex) } }

    expect(overlap.sort).to eq(%w[R75 S74 S76 T75 U74 U78 U80 V69 W68 Y60 Y64])
  end
end
