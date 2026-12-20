# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE Russia-Austria-Hungary scenario (PB 6.1, 6.1.4)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OERUAH::Game }
  let(:game) { new_game(%w[a b], klass: klass) }
  let(:land) { game.hexes.select { |hex| %i[white yellow].include?(hex.tile.color) }.map(&:id) }
  let(:munchen) { game.hex_by_id('R49') }
  let(:kbs) { game.corporation_by_id('KBS') }

  it 'offers the Concessions option to two and three players (PB 6.1)' do
    rule = klass.meta::OPTIONAL_RULES.find { |r| r[:sym] == :concessions }

    expect(rule[:players]).to eq([2, 3])
    expect(klass.meta::PLAYER_RANGE).to eq([2, 3])
  end

  it 'uses the Russia-Austria-Hungary opening packet rows (PB 6.1.4)' do
    rows = game.initial_auction_companies.group_by(&:auction_row).transform_values { |cs| cs.map(&:sym) }

    expect(rows.values).to eq([%w[RSC], %w[HMLC], %w[BBE], %w[E F], %w[G L]])
  end

  it 'plays minors E, F, G, L and the six Russian and Austria-Hungarian regionals plus KBS (PB 6.1.4)' do
    regionals = game.corporations.select { |c| c.type == :regional }

    expect(game.corporations.select { |c| c.type == :minor }.map(&:id).sort).to eq(%w[E F G L])
    expect(regionals.map(&:id).sort).to eq(%w[KBS LRZD MAV MKV MSP SB WW])
  end

  it 'sets KBS up in Munchen with Austria-Hungary track rights (PB 6.1.4)' do
    expect(kbs.coordinates).to eq('R49')
    expect(game.class::CORPORATIONS_TRACK_RIGHTS['KBS']).to eq('AH')
  end

  it 'hands out two track rights chits each for Russia and Austria-Hungary (PB 6.1.4)' do
    expect(game.minor_available_regions).to eq('RU' => 2, 'AH' => 2)
  end

  it 'places Munchen as a yellow Y city of revenue 30 with exits 0, 3, 4 and 5 (PB 6.1.4)' do
    tile = munchen.tile
    city = tile.cities.first

    expect(tile.color).to eq(:yellow)
    expect(tile.label.to_s).to eq('Y')
    expect(game.location_name('R49')).to eq('München')
    expect(tile.cities.size).to eq(1)
    expect(city.revenue[:yellow]).to eq(30)
    expect(tile.exits.sort).to eq([0, 3, 4, 5])
  end

  it 'considers Munchen within the Austria-Hungary track rights zone (PB 6.1.4)' do
    expect(game.region_for_hex(munchen)).to eq('AH')
  end

  it 'leaves R47 and Q48 out of play (PB 6.1.4)' do
    expect(game.hex_by_id('R47')).to be_nil
    expect(game.hex_by_id('Q48')).to be_nil
  end

  it 'draws Munchen edges 1 and 2 as red impassable borders (BGG 1193621)' do
    borders = munchen.tile.borders.map { |b| [b.edge, b.type, b.color] }

    expect(borders).to contain_exactly([1, :impassable, :red], [2, :impassable, :red])
    expect(game.out_of_play_edge?(munchen, 1)).to be(false)
    expect(game.out_of_play_edge?(munchen, 2)).to be(false)
  end

  it 'allows a single rotation of green 207 on Munchen, keeping exits 0, 3, 4 and 5 (BGG 1193621)' do
    corporation = kbs
    corporation.owner = game.players.first
    city = munchen.tile.cities.first
    city.place_token(corporation, corporation.next_token)
    round = Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::Track], round_num: 1)
    round.entities = [corporation]
    round.instance_variable_set(:@current_operator, corporation)
    enter_round!(game, round)
    step = round_step(round, Engine::Game::G18OE::Step::Track)
    tile = game.tiles.find { |t| t.name == '207' }
    game.phase.next! until game.phase.tiles.include?(:green)
    legal = step.legal_tile_rotations(corporation, munchen, tile)
    tile.rotate!(legal.first)

    expect(legal.size).to eq(1)
    expect(tile.exits.sort).to eq([0, 3, 4, 5])
  end

  it 'counts Munchen as land of an Austria-Hungary national, not as a red zone (PB 6.1.4)' do
    national = game.corporation_by_id('KBS')

    expect(game.national_zone_hexes(national).map(&:id)).to include('R49')
    expect(game.national_red_zones(national)).to be_empty
  end

  it 'puts Napoli on Brindisi as a red offboard with a public port on exit 4 and the ferry to Corfu (PB 6.1.4)' do
    hex = game.hex_by_id('AB57')

    expect(hex.tile.color).to eq(:red)
    expect(hex.tile.label.to_s).to eq('N')
    expect(game.location_name('AB57')).to eq('Napoli')
    expect(game.ports['AB57']).to eq(4 => { port: :public, ferries: [{ hex: 'AE68', exit: 1, distance: 1 }] })
  end

  it 'puts Berlin on O56 (PB 6.1.4)' do
    expect(game.hex_by_id('O56').tile.color).to eq(:red)
    expect(game.location_name('O56')).to eq('Berlin')
  end

  it 'has land in the Russia, Austria-Hungary, Balkan and Munchen areas only (PB 6.1.4)' do
    expected = %w[RU AH].flat_map { |zone| game.class::NATIONAL_REGION_HEXES[zone] } +
      %w[BRS OTT GR].flat_map { |zone| Engine::Game::G18OE::Map::BALKAN_REGION_HEXES[zone] }

    expect(land - expected).to be_empty
    expect(expected - game.hexes.map(&:id)).to be_empty
    expect(land).to include('AE72')
    expect(land).to include('AE72')
    expect(land).not_to include('O50', 'Z47')
  end

  it 'allows three Mediterranean and no North Sea port authorities (PB 6.1.4)' do
    expect(game.class::PORT_AUTHORITIES).to eq(north_sea: 0, mediterranean: 3)
  end

  it 'draws three Russian green, two Austria-Hungarian yellow and three Balkan white patronage tiles (PB 6.1.4)' do
    (1..30).each do |seed|
      seeded = klass.new(%w[a b], seed: seed)
      data = seeded.hexes.select { |hex| hex.tile.patronage }.map { |hex| Engine::Game::G18OE::Map::PATRONAGE_TILES[hex.id] }

      expect(data.map { |d| [d[:group], d[:zone]] }.tally.select { |(group, _), _| group != :white }).to eq(
        [:green, 'R'] => 3, [:yellow, 'A'] => 2
      )
      expect(data.count { |d| d[:group] == :white }).to eq(3)
    end
  end

  it 'runs the Orient Express from Berlin or Sankt-Peterburg to Constantinople (PB 6.1.4)' do
    expect(game.orient_express_origin_hexes.map(&:id)).to include('O56', 'C74')
    expect(game.orient_express_destination_hexes.map(&:id)).to eq(%w[AA82 AB73])
  end

  it 'has three Pullman cars in the depot and no Minor M (PB 6.1.4)' do
    expect(game.depot.upcoming.count { |train| game.pullman?(train) }).to eq(3)
    expect(game.corporation_by_id('M')).to be_nil
  end
end
