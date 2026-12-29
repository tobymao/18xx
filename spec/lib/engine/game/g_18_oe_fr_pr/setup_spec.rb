# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE France-Prussia scenario (PB 6.1, 6.1.1)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEFRPR::Game }
  let(:game) { new_game(%w[a b], klass: klass) }
  let(:london) { game.hex_by_id('M28') }
  let(:regional) { game.corporations.find { |c| c.type == :regional } }
  let(:major) { start_major!(game, 'PLM', game.players.first) }

  it 'uses the France/Prussia opening packet rows (PB 6.1.1)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[PeC], %w[WS], %w[BBBT], %w[CCTC WCF], %w[C F], %w[J M]])
  end

  it 'plays minors C, F, J, M and four French and four Prussia/Holland/Switzerland regionals' do
    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[C F J M])
    expect(game.corporations.select { |c| c.type == :regional }.map { |c| game.class::CORPORATIONS_TRACK_RIGHTS[c.id] }
      .tally).to eq('FR' => 4, 'PHS' => 4)
  end

  it 'allows only one regional removal by stock action across track rights zones (PB 6.1)' do
    zones = game.class::CORPORATIONS_TRACK_RIGHTS
    regionals = game.corporations.select { |c| c.type == :regional }
    first = regionals.find { |c| zones[c.id] == 'FR' }
    second = regionals.find { |c| zones[c.id] == 'PHS' }

    expect(regionals.size).to eq(8)
    expect(game.removable_regional?(first)).to be(true)

    game.remove_regional!(first)

    expect(game.removable_regional?(second)).to be(false)
  end

  it 'hands out two track rights chits each for France and Prussia/Holland/Switzerland' do
    expect(game.minor_available_regions).to eq('FR' => 2, 'PHS' => 2)
  end

  it 'gives Minor M three Pullman cars' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(3)
  end

  it 'has land only in the France/Belgium and Prussia/Holland/Switzerland zones plus London (PB 6.1.1)' do
    land = game.hexes.select { |hex| hex.tile.color == :white || hex.tile.color == :yellow }.map(&:id)
    allowed = %w[FR PHS].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] } + %w[M28]

    expect(land - allowed).to be_empty
    expect(land).to include('M28')
    expect((land & game.class::NATIONAL_REGION_HEXES['UK']) - %w[M28]).to be_empty
  end

  it 'plays on both map boards, keeping the east board seas (PB 6.1)' do
    expect(game.hexes.map(&:id)).to include('V81', 'Z87', 'E60')
  end

  it 'puts red-zone tiles on Madrid, Napoli, Wien and Sankt-Peterburg' do
    expect(%w[X23 V39 P51 I66].map { |id| game.hex_by_id(id).tile.color }).to eq(%i[red red red red])
    expect(%w[X23 V39 P51 I66].map { |id| game.location_name(id) }).to eq(%w[Madrid Napoli Wien Sankt-Peterburg])
  end

  it 'keeps London on its base tile with the offshore public port and Lille ferry (PB 6.1.1)' do
    expect(london.tile.color).not_to eq(:red)
    expect(game.ports['M28']).to eq(
      :offshore => { hex: 'M32', port: :public },
      5 => { ferries: [{ hex: 'N31', exit: 1, distance: 0 }] },
    )
    expect(game.ferry_links('N31', 1)).to eq([[['M28', 5], 0]])
  end

  it 'lets no regional lay track in London (PB 6.1.1)' do
    expect(game.hex_within_national_region?(regional, london)).to be(false)
  end

  it 'lets a major lay track in London only once track rights are released (BGG 1168386)' do
    expect(game.hex_within_national_region?(major, london)).to be(false)

    game.minor_merged

    expect(game.hex_within_national_region?(major, london)).to be(true)
  end

  it 'bars a non-major from running to London before track rights are released (BGG 1168386)' do
    expect(game.can_run_to?(regional, london)).to be(false)
  end

  it 'lets a major run to London before track rights are released (BGG 1168386)' do
    expect(game.can_run_to?(major, london)).to be(true)
  end

  it 'lets a non-major run to London once track rights are released (BGG 1168386)' do
    game.minor_merged

    expect(game.can_run_to?(regional, london)).to be(true)
  end

  it 'lets a non-major run to an ordinary in-zone hex before release' do
    expect(game.can_run_to?(regional, game.hex_by_id('N31'))).to be(true)
  end

  it 'runs the Orient Express from Sankt-Peterburg or Wien to New York or North Africa (PB 6.1.1)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('I66', 'P51')
    expect(game.orient_express_destination_hexes.map(&:id).sort).to eq(%w[AD1 N1])
  end

  it 'draws two pink Prussian and two yellow French patronage tiles' do
    tiles = game.hexes.select { |hex| hex.tile.patronage }.map(&:id)
    data = tiles.map { |id| Engine::Game::G18OE::Map::PATRONAGE_TILES[id] }

    expect(data.map { |d| [d[:group], d[:zone]] }.tally).to eq([:pink, 'P'] => 2, [:yellow, 'F'] => 2)
  end

  it 'limits port authorities to four North Sea and two Mediterranean, one per major' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 4, mediterranean: 2)
    expect(game.class::PORT_AUTHORITY_LIMIT).to eq(1)
  end
end
