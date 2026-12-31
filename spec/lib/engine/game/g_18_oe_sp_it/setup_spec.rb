# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE Spain-Italy scenario (PB 6.1, 6.1.3)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OESPIT::Game }
  let(:game) { new_game(%w[a b], klass: klass) }
  let(:land) { game.hexes.select { |hex| %i[white yellow].include?(hex.tile.color) }.map(&:id) }
  let(:wien_zone_names) { ['Wien', 'Sankt-Peterburg', 'Levant', 'Alexandria & Suez'] }

  it 'offers the Concessions option to two and three players (PB 6.1)' do
    rule = klass.meta::OPTIONAL_RULES.find { |r| r[:sym] == :concessions }

    expect(rule[:players]).to eq([2, 3])
    expect(klass.meta::PLAYER_RANGE).to eq([2, 3])
  end

  it 'uses the Spain-Italy opening packet rows (PB 6.1.3)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[PeC], %w[SHTC], %w[BBE], %w[D F], %w[H L]])
  end

  it 'plays minors D, F, H, L and seven regionals from Spain, Italy and the Balkans (PB 6.1.3)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[D F H L])
    expect(regionals.size).to eq(7)
    expect(regionals.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }.tally).to eq('SP' => 3, 'IT' => 2, 'BAL' => 2)
  end

  it 'moves WW to Athinai and MKV to Jassy, both with Balkan track rights (PB 6.1.3)' do
    ww = game.corporation_by_id('WW')
    mkv = game.corporation_by_id('MKV')

    expect([ww.coordinates, mkv.coordinates]).to eq(%w[AE72 S76])
    expect([ww, mkv].map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }).to eq(%w[BAL BAL])
  end

  it 'hands out two track rights chits each for Spain, Italy and the Balkans (PB 6.1.3)' do
    expect(game.minor_available_regions).to eq('SP' => 2, 'IT' => 2, 'BAL' => 2)
  end

  it 'charges 10 for Balkan track rights (PB 6.1.3)' do
    expect(game.track_rights_cost('BAL')).to eq(10)
  end

  it 'names the Balkan zone in the map legend (PB 6.1.3)' do
    expect(game.track_rights_legend_rows.last).to include(['Balkan (BAL)', '£10', '2'])
  end

  it 'assigns the hexes cut by the Balkan boundary and the Balkan red zones to the Balkan zone (PB 6.1.3)' do
    expect(%w[S76 U78 T75 V63 R77 AE72 W74].map { |id| game.region_for_hex(game.hex_by_id(id)) }).to all(eq('BAL'))
  end

  it 'treats Wien, Sankt-Peterburg, the Levant and Alexandria & Suez as Balkan red zones for the nationals (PB 6.1.3)' do
    expect(game.national_red_zones(game.corporation_by_id('WW'))).to eq(wien_zone_names)
  end

  it 'lets a minor with the Balkan chit start in Bucharest or Sofia (PB 6.1.3)' do
    minor = game.corporation_by_id('D')
    fund!(game, minor, 100)

    expect(game.home_token_locations(minor).map(&:id)).to include('W74', 'Y70')
  end

  it 'gives a Balkan minor the 20% terrain discount on Balkan hexes (PB 6.1.3)' do
    minor = game.corporation_by_id('D')
    game.claim_region!(minor, 'BAL')
    hex = game.hex_by_id('U80')
    tile = game.tiles.first
    tile.upgrades.replace([Engine::Part::Upgrade.new(100, [:river])])

    expect(game.upgrade_cost(tile, hex, minor, minor, log: false)).to eq(80)
  end

  it 'has three Pullman cars in the depot and no Minor M (PB 6.1.3)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(3)
    expect(game.corporation_by_id('M')).to be_nil
  end

  it 'has land in the Spain, Italy and Balkan zones only (PB 6.1.3)' do
    expected = %w[SP IT BAL].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] }

    expect(land - expected).to be_empty
    expect(expected - game.hexes.map(&:id)).to be_empty
  end

  it 'puts red-zone tiles on Paris, Berlin, Wien and Sankt-Peterburg (PB 6.1.3)' do
    ids = %w[X33 T45 V63 R77]

    expect(ids.map { |id| game.hex_by_id(id).tile.color }).to all(eq(:red))
    expect(ids.map { |id| game.location_name(id) }).to eq(%w[Paris Berlin Wien Sankt-Peterburg])
  end

  it 'runs the Orient Express from New York, Madrid or Berlin to Constantinople (PB 6.1.3)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('N1', 'Y14', 'T45')
    expect(game.orient_express_destination_hexes.map(&:id)).to eq(%w[AA82 AB73])
  end

  it 'draws two Italian and three Spanish green and three Balkan white patronage tiles, never Jassy (PB 6.1.3, Errata 16)' do
    (1..30).each do |seed|
      seeded = klass.new(%w[a b], seed: seed)
      data = seeded.hexes.select { |hex| hex.tile.patronage }.map { |hex| [hex.id, Engine::Game::G18OE::Map::PATRONAGE_TILES[hex.id]] }

      expect(data.map { |_, d| [d[:group], d[:zone]] }.tally.select { |(_, z), _| %w[I S].include?(z) }.values.sort).to eq([2, 3])
      expect(data.count { |_, d| d[:group] == :white }).to eq(3)
      expect(data.map(&:first)).not_to include('S76')
    end
  end

  it 'allows three North Sea and six Mediterranean port authorities, one of each per major (PB 6.1.3)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 3, mediterranean: 6)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(2)
  end
end
