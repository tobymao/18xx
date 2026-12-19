# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE UK-France-Prussia scenario (PB 6.2, 6.2.2)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEUKFRPR::Game }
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

  it 'uses the UK-France-Prussia opening packet rows (PB 6.2.2)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[PeC], %w[BBBT], %w[SHTC CCTC], %w[WCF SML], %w[A B], %w[C F], %w[J M]])
  end

  it 'places concessions 1 to 5 below the packet in rows 8, 9 and 10 (PB 6.2)' do
    game = new_game(%w[a b c], klass: klass, optional_rules: [:concessions])
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.slice(8, 9, 10)).to eq(8 => %w[CON1], 9 => %w[CON2 CON3], 10 => %w[CON4 CON5])
  end

  it 'plays minors A, B, C, F, J, M and eleven regionals from the UK, France and Prussia (PB 6.2.2)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[A B C F J M])
    expect(regionals.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }.tally).to eq('UK' => 3, 'FR' => 4, 'PHS' => 4)
  end

  it 'allows only one regional removal by stock action across track rights zones (PB 6.2)' do
    zones = game.class::CORPORATIONS_TRACK_RIGHTS
    regionals = game.corporations.select { |c| c.type == :regional }
    first = regionals.find { |c| zones[c.id] == 'UK' }
    second = regionals.find { |c| zones[c.id] == 'FR' }

    expect(regionals.size).to eq(11)
    expect(game.removable_regional?(first)).to be(true)

    game.remove_regional!(first)

    expect(game.removable_regional?(second)).to be(false)
  end

  it 'gives Minor M five Pullman cars (PB 6.2.2)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(5)
    expect(game.corporation_by_id('M').abilities.map(&:description).join).to include('5 Pullman cars')
  end

  it 'hands out two track rights chits each for the UK, France and Prussia (PB 6.2.2)' do
    expect(game.minor_available_regions).to eq('UK' => 2, 'FR' => 2, 'PHS' => 2)
  end

  it 'keeps the sixth chit available after five are claimed, none removed per rule 9.1 (PB 6.2.2)' do
    %w[A B C F J].zip(%w[UK UK FR FR PHS]).each { |id, zone| game.claim_region!(game.corporation_by_id(id), zone) }

    expect(game.minor_available_regions).to eq('PHS' => 1)
  end

  it 'removes the remaining chits once all six are claimed (PB 6.2.2)' do
    %w[A B C F J M].zip(%w[UK UK FR FR PHS PHS]).each { |id, zone| game.claim_region!(game.corporation_by_id(id), zone) }

    expect(game.minor_available_regions).to be_empty
  end

  it 'has land only in the UK, France/Belgium and Prussia/Holland/Switzerland zones (PB 6.2.2)' do
    land = game.hexes.select { |hex| hex.tile.color == :white || hex.tile.color == :yellow }.map(&:id)
    allowed = %w[UK FR PHS].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] }

    expect(land - allowed).to be_empty
    expect(land).to include('M28')
  end

  it 'treats London as ordinary UK land a regional may run to (PB 6.2.2)' do
    regional = game.corporations.find { |c| c.type == :regional }

    expect(game.can_run_to?(regional, game.hex_by_id('M28'))).to be(true)
  end

  it 'puts red-zone tiles on Madrid, Napoli, Wien and Sankt-Peterburg (PB 6.2.2)' do
    expect(%w[X23 V39 P51 I66].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red red red])
    expect(%w[X23 V39 P51 I66].map { |id| game.location_name(id) }).to eq(%w[Madrid Napoli Wien Sankt-Peterburg])
  end

  it 'runs the Orient Express from Sankt-Peterburg or Wien to New York or North Africa (PB 6.2.2)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('I66', 'P51')
    expect(game.orient_express_destination_hexes.map(&:id).sort).to eq(%w[AD1 N1])
  end

  it 'draws three pink patronage tiles from the UK and Prussia and two yellow French ones (PB 6.2.2)' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    data = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id] }

    expect(data.map { |d| d[:group] }.tally).to eq(pink: 3, yellow: 2)
    expect(data.select { |d| d[:group] == :pink }.map { |d| d[:zone] }).to all(satisfy { |z| %w[U P].include?(z) })
    expect(data.select { |d| d[:group] == :yellow }.map { |d| d[:zone] }).to all(eq('F'))
  end

  it 'allows six North Sea and two Mediterranean port authorities, one per major (PB 6.2.2)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 6, mediterranean: 2)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(1)
  end
end
