# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE UK-Spain scenario (PB 6.1, 6.1.6)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEUKSP::Game }
  let(:game) { new_game(%w[a b], klass: klass) }

  it 'uses the UK-Spain opening packet rows (PB 6.1.6)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[RSC], %w[WS], %w[SHTC], %w[HMLC], %w[B D], %w[F H]])
  end

  it 'plays minors B, D, F, H and three UK and three Spanish regionals' do
    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[B D F H])
    expect(game.corporations.select { |c| c.type == :regional }.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }
      .tally).to eq('UK' => 3, 'SP' => 3)
  end

  it 'hands out two track rights chits each for the UK and Spain' do
    expect(game.minor_available_regions).to eq('UK' => 2, 'SP' => 2)
  end

  it 'has no Mail Contract without Minor K' do
    expect(game.company_by_id('MAIL')).to be_nil
  end

  it 'has three Pullman cars' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(3)
  end

  it 'has land only in the UK and Spanish zones' do
    land = game.hexes.select { |hex| hex.tile.color == :white || hex.tile.color == :yellow }.map(&:id)
    uk_sp = %w[UK SP].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] }

    expect(land & (game.class::NATIONAL_REGION_HEXES['FR'] - uk_sp)).to be_empty
    expect(land - uk_sp).to be_empty
  end

  it 'puts red-zone tiles on Paris, Berlin and Constantinople' do
    expect(%w[W24 L37 AE46].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red red])
  end

  it 'gives Berlin only the German Bight port arrow (BGG ruling)' do
    expect(game.ports['L37']).to eq(2 => { port: :public })
  end

  it 'takes Orient Express origins from Madrid and London' do
    names = game.orient_express_origin_hexes.map(&:location_name).uniq.sort

    expect(names).to eq(%w[London Madrid])
  end

  it 'draws three green Spanish and two pink UK patronage tiles' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    groups = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id][:group] }.tally

    expect(groups).to eq(green: 3, pink: 2)
  end

  it 'limits port authorities to four North Sea and six Mediterranean, two per major' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 4, mediterranean: 6)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(2)
  end

  it 'skips the free Pullman when no Minor M exists' do
    expect { game.event_pullmans_available! }.not_to raise_error
  end

  it 'pays no Pullman royalty when no Minor M exists' do
    cash = game.bank.cash

    expect { game.pay_pullman_royalty! }.not_to raise_error
    expect(game.bank.cash).to eq(cash)
  end
end
