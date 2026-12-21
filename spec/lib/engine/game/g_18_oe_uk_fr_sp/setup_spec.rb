# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE UK-France-Spain scenario (PB 6.2, 6.2.1)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEUKFRSP::Game }
  let(:game) { scenario(2) }

  def scenario(players, optional_rules: [])
    new_game(Array.new(players) { |i| "p#{i}" }, klass: klass, optional_rules: optional_rules)
  end

  it 'gives two, three and four players the medium starting capital without concessions (PB 6.2)' do
    expect([2, 3, 4].map { |n| scenario(n).players.first.cash }).to eq([1300, 870, 650])
  end

  it 'gives two, three and four players the medium starting capital with concessions (PB 6.2)' do
    expect([2, 3, 4].map { |n| scenario(n, optional_rules: [:concessions]).players.first.cash }).to eq([1350, 900, 675])
  end

  it 'sets the certificate limit to 36, 24 and 18 (PB 6.2)' do
    expect([2, 3, 4].map { |n| scenario(n).cert_limit }).to eq([36, 24, 18])
  end

  it 'offers the Concessions option to two, three and four players' do
    rule = klass.meta::OPTIONAL_RULES.find { |r| r[:sym] == :concessions }

    expect(rule[:players]).to eq([2, 3, 4])
    expect(klass.meta::PLAYER_RANGE).to eq([2, 4])
  end

  it 'sets the bank to 27,000 (PB 6.2)' do
    expect(game.bank.cash).to eq(27_000 - (1300 * 2))
  end

  it 'uses the medium train counts, 15 level 2 to 4 level 8 (PB 6.2)' do
    counts = game.depot.trains.reject(&:unlimited).group_by(&:name).transform_values(&:size)

    expect(counts).to include('2+2' => 15, '3' => 10, '4' => 5, '5' => 4, '6' => 3, '7+7' => 7, '8+8' => 4)
  end

  it 'puts the Level 8 card under the second level 7 train, not the first (PB 6.2)' do
    sevens = game.depot.trains.select { |train| train.name == '7+7' && !train.unlimited }

    expect(sevens.map { |train| train.events.any? { |event| event['type'] == 'level_8_available' } })
      .to eq([false, true, false, false, false, false, false])
  end

  it 'uses the UK-France-Spain opening packet rows (PB 6.2.1)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[PeC], %w[SHTC WCF], %w[HMLC SML], %w[B C], %w[D F], %w[H M]])
  end

  it 'places concessions 1 to 5 below the packet in rows 7, 8 and 9 (PB 6.2)' do
    rows = scenario(3, optional_rules: [:concessions]).initial_auction_companies.group_by(&:auction_row)
      .transform_values { |cs| cs.map(&:sym) }

    expect(rows.slice(7, 8, 9)).to eq(7 => %w[CON1], 8 => %w[CON2 CON3], 9 => %w[CON4 CON5])
  end

  it 'plays minors B, C, D, F, H, M and ten regionals from the UK, France and Spain (PB 6.2.1)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[B C D F H M])
    expect(regionals.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }.tally).to eq('UK' => 3, 'FR' => 4, 'SP' => 3)
  end

  it 'floats at most nine regionals (PB 6.2)' do
    expect(game.max_floated_regionals).to eq(9)
  end

  it 'gives Minor M five Pullman cars (PB 6.2.1)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(5)
    expect(game.corporation_by_id('M').abilities.map(&:description).join).to include('5 Pullman cars')
  end

  it 'hands out two track rights chits each for the UK, France and Spain (PB 6.2)' do
    expect(game.minor_available_regions).to eq('UK' => 2, 'FR' => 2, 'SP' => 2)
  end

  it 'puts red-zone tiles on Berlin and Constantinople (PB 6.2.1)' do
    expect(%w[P39 AE46].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red])
  end

  it 'takes Orient Express origins from Paris, London and Madrid (PB 6.2.1)' do
    names = game.orient_express_origin_hexes.map(&:location_name).uniq.sort

    expect(names).to eq(%w[London Madrid Paris])
  end

  it 'draws three green Spanish, two yellow French and one pink UK patronage tile (PB 6.2.1)' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    groups = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id][:group] }.tally

    expect(groups).to eq(green: 3, yellow: 2, pink: 1)
  end

  it 'allows eight North Sea and eight Mediterranean port authorities, one of each type per major (PB 6.2.1)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 8, mediterranean: 8)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(2)
  end
end
