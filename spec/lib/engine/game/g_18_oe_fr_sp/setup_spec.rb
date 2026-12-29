# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE France-Spain scenario (PB 6.1, 6.1.7)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEFRSP::Game }
  let(:game) { new_game(%w[a b], klass: klass) }

  it 'uses the France-Spain opening packet rows (PB 6.1.7)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[PeC], %w[SHTC], %w[WCF], %w[HMLC], %w[D F], %w[H M]])
  end

  it 'plays minors D, F, H, M and four French and three Spanish regionals' do
    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[D F H M])
    expect(game.corporations.select { |c| c.type == :regional }.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }
      .tally).to eq('FR' => 4, 'SP' => 3)
  end

  it 'hands out two track rights chits each for France and Spain' do
    expect(game.minor_available_regions).to eq('FR' => 2, 'SP' => 2)
  end

  it 'gives Minor M three Pullman cars' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(3)
  end

  it 'has land only in the French and Spanish zones' do
    land = game.hexes.select { |hex| hex.tile.color == :white || hex.tile.color == :yellow }.map(&:id)
    fr_sp = %w[FR SP].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] }

    expect(land - fr_sp).to be_empty
    expect(land & game.class::NATIONAL_REGION_HEXES['UK']).to be_empty
  end

  it 'puts red-zone tiles on London, Berlin and Constantinople' do
    expect(%w[M28 P39 AE46].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red red])
  end

  it 'makes London a public port at exit 0 and keeps its ferry to Lille, without an offshore entry (PB 6.1.7)' do
    expect(game.ports['M28']).to eq(
      0 => { port: :public },
      5 => { ferries: [{ hex: 'N31', exit: 1, distance: 0 }] },
    )
  end

  it 'links the Lille-London ferry both ways' do
    expect(game.ferry_links('N31', 1)).to eq([[['M28', 5], 0]])
    expect(game.ferry_links('M28', 5)).to eq([[['N31', 1], 0]])
  end

  it 'places the White Cliffs Ferry placeholder in Lille' do
    expect(game.wcf_placeholder).not_to be_nil
  end

  it 'takes Orient Express origins from Paris, London and Madrid' do
    names = game.orient_express_origin_hexes.map(&:location_name).uniq.sort

    expect(names).to eq(%w[London Madrid Paris])
  end

  it 'draws three green Spanish and two yellow French patronage tiles' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    groups = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id][:group] }.tally

    expect(groups).to eq(green: 3, yellow: 2)
  end

  it 'limits port authorities to four North Sea and six Mediterranean, two per major' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 4, mediterranean: 6)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(2)
  end
end
