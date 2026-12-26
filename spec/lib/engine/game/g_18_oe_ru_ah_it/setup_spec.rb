# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE Russia-Austria-Hungary-Italy scenario (PB 6.2, 6.2.4)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OERUAHIT::Game }
  let(:game) { new_game(%w[a b], klass: klass) }
  let(:land) { game.hexes.select { |hex| %i[white yellow].include?(hex.tile.color) }.map(&:id) }
  let(:munchen) { game.hex_by_id('R49') }
  let(:bjv) { game.corporation_by_id('BJV') }
  let(:dsj) { game.corporation_by_id('DSJ') }

  it 'offers the Concessions option to two to four players (PB 6.2)' do
    rule = klass.meta::OPTIONAL_RULES.find { |r| r[:sym] == :concessions }

    expect(rule[:players]).to eq([2, 3, 4])
    expect(klass.meta::PLAYER_RANGE).to eq([2, 4])
  end

  it 'uses the Russia-Austria-Hungary-Italy opening packet rows (PB 6.2.4)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[RSC], %w[WS], %w[SHTC CCTC], %w[HMLC BBE], %w[D E], %w[F G], %w[K L]])
  end

  it 'plays minors D, E, F, G, K, L and eleven regionals including KBS, BJV and DSJ (PB 6.2.4)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[D E F G K L])
    expect(regionals.size).to eq(11)
    expect(regionals.map(&:id)).to include('KBS', 'BJV', 'DSJ')
  end

  it 'relocates BJV to Bucharest and DSJ to Beograd with Bulgaria/Romania/Serbia track rights (PB 6.2.4)' do
    expect([bjv.coordinates, dsj.coordinates]).to eq(%w[W74 W64])
    expect([bjv, dsj].map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }).to eq(%w[BRS BRS])
  end

  it 'charges 10 for Bulgaria/Romania/Serbia track rights (PB 6.2.4)' do
    expect(game.track_rights_cost('BRS')).to eq(10)
  end

  it 'names the Bulgaria/Romania/Serbia zone in the map legend with no minor chits (PB 6.2.4)' do
    expect(game.track_rights_legend_rows.last).to include(['Bulgaria, Romania, Serbia (BRS)', '£10', '0'])
  end

  it 'gives a Bulgaria/Romania/Serbia regional the 20% terrain discount on its hexes (PB 6.2.4)' do
    hex = game.hex_by_id('U80')
    tile = game.tiles.first
    tile.upgrades.replace([Engine::Part::Upgrade.new(100, [:river])])

    expect(game.upgrade_cost(tile, hex, bjv, bjv, log: false)).to eq(80)
  end

  it 'hands out two chits each for Russia, Austria-Hungary and Italy, none for the Balkans (PB 6.2.4)' do
    expect(game.minor_available_regions).to eq('RU' => 2, 'AH' => 2, 'IT' => 2)
  end

  it 'lets no minor start in a Bulgaria/Romania/Serbia city (PB 6.2.4)' do
    minor = game.corporation_by_id('D')
    fund!(game, minor, 100)

    expect(game.home_token_locations(minor).map { |hex| game.region_for_hex(hex) }.uniq - %w[RU AH IT]).to be_empty
  end

  it 'places Munchen in the Austria-Hungary zone as in the Russia-Austria-Hungary scenario (PB 6.2.4)' do
    expect(munchen.tile.color).to eq(:yellow)
    expect(munchen.tile.exits.sort).to eq([0, 3, 4, 5])
    expect(game.region_for_hex(munchen)).to eq('AH')
    expect(game.corporation_by_id('KBS').coordinates).to eq('R49')
    expect(game.hex_by_id('R47')).to be_nil
    expect(game.hex_by_id('Q48')).to be_nil
  end

  it 'has land in the Russia, Austria-Hungary, Italy, Balkan, Greek and Ottoman zones only (PB 6.2.4)' do
    expected = %w[RU AH IT BRS GR OTT].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] }

    expect(land - expected).to be_empty
    expect(expected - game.hexes.map(&:id)).to be_empty
    expect(land).to include('AE72', 'Z47', 'R49')
    expect(land).not_to include('W22', 'O50')
  end

  it 'puts red-zone tiles on Berlin, Paris and Munchen (PB 6.2.4)' do
    expect(%w[O56 T37].map { |id| game.hex_by_id(id).tile.color }).to all(eq(:red))
    expect(%w[O56 T37 R49].map { |id| game.location_name(id) }).to eq(%w[Berlin Paris München])
  end

  it 'lets a Bulgaria/Romania/Serbia national serve Greece and the Ottoman Empire (PB 6.2.4)' do
    ids = game.national_zone_hexes(bjv).map(&:id)

    expect(ids).to include('W74', 'AE72', 'AA82')
    expect(ids).not_to include('R49', 'Z47')
  end

  it 'counts the Levant and Alexandria & Suez as the Balkan national red zones (PB 6.2.4)' do
    expect(game.national_red_zones(bjv)).to contain_exactly('Levant', 'Alexandria & Suez')
  end

  it 'treats a Greek city as tokened for a Balkan national (PB 6.2.4)' do
    national = game.corporation_by_id('DSJ')
    national.type = :national

    expect(game.city_tokened_by?(game.hex_by_id('AE72').tile.cities.first, national)).to be true
  end

  it 'includes Munchen in the zone hexes of an Austria-Hungary national (PB 6.2.4)' do
    national = game.corporation_by_id('KBS')

    expect(game.national_zone_hexes(national).map(&:id)).to include('R49')
  end

  it 'allows four Mediterranean and no North Sea port authorities (PB 6.2.4)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 0, mediterranean: 4)
  end

  it 'draws three Russian, two Italian, two Austrian and three Balkan patronage tiles (PB 6.2.4)' do
    (1..30).each do |seed|
      seeded = klass.new(%w[a b], seed: seed)
      data = seeded.hexes.select { |hex| hex.tile.patronage }.map { |hex| Engine::Game::G18OE::Map::PATRONAGE_TILES[hex.id] }

      expect(data.reject { |d| d[:group] == :white }.map { |d| [d[:group], d[:zone]] }.tally).to eq(
        [:green, 'R'] => 3, [:green, 'I'] => 2, [:yellow, 'A'] => 2
      )
      expect(data.count { |d| d[:group] == :white }).to eq(3)
    end
  end

  it 'runs the Orient Express from Finland, Sankt-Peterburg, Paris or North Africa to Constantinople (PB 6.2.4)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('A64', 'C74', 'T37', 'AD1')
    expect(game.orient_express_destination_hexes.map(&:id)).to eq(%w[AA82 AB73])
  end

  it 'has five Pullman cars in the depot and no Minor M (PB 6.2.4)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(5)
    expect(game.corporation_by_id('M')).to be_nil
  end
end
