# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE UK-Prussia-Scandinavia scenario (PB 6.2, 6.2.3)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEUKPRSC::Game }
  let(:game) { new_game(%w[a b], klass: klass) }

  it 'offers the Concessions option to two, three and four players' do
    rule = klass.meta::OPTIONAL_RULES.find { |r| r[:sym] == :concessions }

    expect(rule[:players]).to eq([2, 3, 4])
    expect(klass.meta::PLAYER_RANGE).to eq([2, 4])
  end

  it 'gives two, three and four players the medium starting capital (PB 6.2)' do
    expect([2, 3, 4].map { |n| new_game(Array.new(n) { |i| "p#{i}" }, klass: klass).players.first.cash })
      .to eq([1300, 870, 650])
  end

  it 'uses the UK-Prussia-Scandinavia opening packet rows (PB 6.2.3)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[RSC], %w[WS HMLC], %w[BBE SML], %w[C D], %w[F H], %w[K L]])
  end

  it 'places concessions 1 to 5 below the packet in rows 7, 8 and 9 (PB 6.2)' do
    game = new_game(%w[a b c], klass: klass, optional_rules: [:concessions])
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.slice(7, 8, 9)).to eq(7 => %w[CON1], 8 => %w[CON2 CON3], 9 => %w[CON4 CON5])
  end

  it 'adds the Mail Contract because Minor K is in the packet (PB 6.2.3)' do
    expect(game.company_by_id('MAIL')).not_to be_nil
  end

  it 'plays minors C, D, F, H, K, L and nine regionals from the UK, Prussia and Scandinavia (PB 6.2.3)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[C D F H K L])
    expect(regionals.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }.tally).to eq('UK' => 3, 'PHS' => 4, 'SC' => 2)
  end

  it 'hands out two track rights chits each for the UK, Prussia and Scandinavia (PB 6.2.3)' do
    expect(game.minor_available_regions).to eq('UK' => 2, 'PHS' => 2, 'SC' => 2)
  end

  it 'has five Pullman cars in the depot and no Minor M (PB 6.2.3)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(5)
    expect(game.corporation_by_id('M')).to be_nil
  end

  it 'has land only in the UK, Prussia/Holland/Switzerland and Scandinavia zones (PB 6.2.3)' do
    land = game.hexes.select { |hex| hex.tile.color == :white || hex.tile.color == :yellow }.map(&:id)
    allowed = %w[UK PHS SC].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] }

    expect(land - allowed).to be_empty
  end

  it 'puts red-zone tiles on Paris, Napoli, Wien and Sankt-Peterburg (PB 6.2.3)' do
    expect(%w[N31 U42 P51 I66].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red red red])
    expect(%w[N31 U42 P51 I66].map { |id| game.location_name(id) }).to eq(%w[Paris Napoli Wien Sankt-Peterburg])
  end

  it 'keeps the ferry between London and Paris and gives Paris no port (PB 6.2)' do
    expect(game.ferry_links('N31', 1)).to eq([[['M28', 5], 0]])
    expect(game.ferry_links('M28', 5)).to eq([[['N31', 1], 0]])
    expect(game.ports['N31'].values.flat_map(&:keys)).to eq([:ferries])
  end

  it 'runs the Orient Express from Sankt-Peterburg or Wien to New York only (PB 6.2.3)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('I66', 'P51')
    expect(game.orient_express_destination_hexes.map(&:id)).to eq(%w[N1])
  end

  it 'draws four pink patronage tiles from the UK and Prussia and the green Scandinavian one (PB 6.2.3)' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    data = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id] }

    expect(data.map { |d| d[:group] }.tally).to eq(pink: 4, green: 1)
    expect(data.select { |d| d[:group] == :pink }.map { |d| d[:zone] }).to all(satisfy { |z| %w[U P].include?(z) })
    expect(tiles).to include('E56')
  end

  it 'allows eight North Sea and no Mediterranean port authorities, one per major (PB 6.2.3)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 8, mediterranean: 0)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(1)
  end
end
