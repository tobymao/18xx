# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE scenario framework' do
  include G18OESpecHelpers

  describe 'Minor D +£40 token (§15.4)' do
    let(:fr_sp) { new_game(%w[a b], klass: Engine::Game::G18OEFRSP::Game) }
    let(:first_level_5) { fr_sp.depot.upcoming.find { |train| train.name == '5' } }

    it 'keeps the Minor D token event on the first level 5 train' do
      expect(first_level_5.events).to include({ 'type' => 'minor_d_token' })
    end

    it 'removes the +£20 token when the first level 5 train is bought' do
      give_company!(fr_sp.players.first, fr_sp.minor_d_private)
      hex = fr_sp.hex_by_id('N31')
      fr_sp.place_minor_d_token!(hex)
      fr_sp.phase.buying_train!(fr_sp.corporation_by_id('D'), first_level_5, fr_sp.depot)

      expect(hex.assigned?(fr_sp.class::MINOR_D_20_TOKEN)).to be(false)
      expect(fr_sp.minor_d_token_name).to eq('+£40')
    end
  end

  describe 'partially playable hexes (BGG 1164347)' do
    it 'does not add out-of-play neighbors as nil connected hexes' do
      ru_ah = Engine::Game::G18OERUAH::Game.new(%w[a b], seed: 1)
      corporation = ru_ah.corporation_by_id('KBS')
      corporation.owner = ru_ah.players.first
      city = ru_ah.hex_by_id('A56').tile.cities.first
      city.place_token(corporation, corporation.next_token, check_tokenable: false)
      ru_ah.graph.clear

      expect(ru_ah.graph.connected_hexes(corporation)).not_to have_key(nil)
    end

    let(:game) { new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game) }

    it 'lets a tile point a spur into out-of-play land' do
      hex = game.hex_by_id('O38')

      expect(game.out_of_play_edge?(hex, 3)).to be(true)
      expect(game.out_of_play_edge?(hex, 4)).to be(true)
      expect(game.out_of_play_edge?(hex, 0)).to be(false)
    end

    it 'lets the track step accept an exit into out-of-play land' do
      step = Engine::Game::G18OE::Step::Track.new(game, [])
      corporation = game.corporation_by_id('C')

      expect(step.hex_neighbor_exists?(corporation, game.hex_by_id('O38'), 3)).to be_truthy
    end

    it 'keeps an impassable border that faces out-of-play land' do
      hex = game.hex_by_id('V21')

      expect(hex.tile.borders.map { |b| [b.edge, b.type] }).to include([1, :impassable])
      expect(game.out_of_play_edge?(hex, 1)).to be(false)
    end

    it 'strips an impassable border that faces a red-zone tile' do
      prsc = new_game(%w[a b], klass: Engine::Game::G18OEUKPRSC::Game)
      hex = prsc.hex_by_id('M30')

      expect(hex.tile.borders.map(&:edge)).not_to include(5)
      expect(hex.neighbors[5]).to eq(prsc.hex_by_id('N31'))
    end

    it 'never treats the base map edge as out of play' do
      ru_ah = new_game(%w[a b], klass: Engine::Game::G18OERUAH::Game)

      expect(ru_ah.out_of_play_edge?(ru_ah.hex_by_id('A66'), 2)).to be(false)
    end

    it 'has no out-of-play edges in the full game' do
      base = new_game(%w[a b c])

      expect(base.hexes.none? { |hex| (0..5).any? { |edge| base.out_of_play_edge?(hex, edge) } }).to be(true)
    end
  end

  describe 'UK-France' do
    let(:klass) { Engine::Game::G18OEUKFR::Game }

    def scenario(optional_rules: [])
      new_game(%w[a b], klass: klass, optional_rules: optional_rules)
    end

    def row_of(game, sym)
      game.companies.find { |company| company.sym == sym }.auction_row
    end

    it 'places the opening packet on rows 1 to 6 (PB 6.1.5)' do
      game = scenario

      expect(%w[PeC SHTC CCTC WCF C H K M].map { |sym| row_of(game, sym) }).to eq([1, 2, 3, 4, 5, 5, 6, 6])
    end

    it 'puts the 1st concession alone below the packet and the others in a pair (PB 6.1)' do
      game = scenario(optional_rules: [:concessions])

      expect(%w[CON1 CON2 CON3].map { |sym| row_of(game, sym) }).to eq([7, 8, 8])
    end

    it 'has no concession cards without the Concessions option (PB 6.1)' do
      expect(scenario.companies.map(&:sym)).not_to include('CON1', 'CON2', 'CON3')
    end

    it 'drops the base ports of the hexes a red-zone tile replaces (PB 6.1)' do
      expect(scenario.ports.keys).not_to include('X23', 'P39')
    end

    it 'gives the Mail Contract to Minor K (PB 6.1.5)' do
      expect(scenario.companies.find { |company| company.sym == 'MAIL' }).not_to be_nil
    end

    it 'uses the packet minors and the United Kingdom and France regionals (PB 6.1.5)' do
      expect(scenario.corporations.map(&:id)).to contain_exactly(*%w[C H K M BEL GSWR GWR LNWR MIDI OU PLM])
    end

    it 'offers one chit pair per scenario zone (PB 6.1.5)' do
      expect(scenario.minor_available_regions).to eq('UK' => 2, 'FR' => 2)
    end

    it 'makes the first 7+7 card carry the level 8 event (PB 6.1)' do
      train = scenario.depot.upcoming.find { |t| t.name == '7+7' }

      expect(train.events.map { |event| event['type'] }).to include('level_8_available')
    end
  end

  describe 'metropolis tiles (PB 6.1 Tiles)' do
    def tile_names(klass)
      new_game(%w[a b], klass: klass).all_tiles.map(&:name).uniq
    end

    it 'drops metropolis tiles for metropolises off the UK-France map' do
      expect(tile_names(Engine::Game::G18OEUKFR::Game)).not_to include(
        'OE5', 'OE7', 'OE8', 'OE13', 'OE14', 'OE16', 'OE18', 'OE27', 'OE29', 'OE38', 'OE39', 'OE41'
      )
    end

    it 'keeps metropolis tiles that serve a metropolis on the UK-France map' do
      expect(tile_names(Engine::Game::G18OEUKFR::Game)).to include(
        'OE4', 'OE6', 'OE12', 'OE15', 'OE17', 'OE26', 'OE28', 'OE30', 'OE37', 'OE40'
      )
    end

    it 'does not count red-zone tiles as metropolises (France/Prussia: Madrid and Wien are red zones)' do
      expect(tile_names(Engine::Game::G18OEFRPR::Game)).not_to include('OE12', 'OE26')
      expect(tile_names(Engine::Game::G18OEFRPR::Game)).to include('OE4', 'OE13', 'OE37')
    end

    it 'keeps every non-metropolis tile' do
      base = new_game(%w[a b c]).all_tiles.map(&:name).uniq
      game = new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game)
      expect(tile_names(Engine::Game::G18OEUKFR::Game)).to include(*base.reject { |name| game.metropolis_tile_name?(name) })
    end

    it 'keeps every metropolis tile in the full game' do
      expect(new_game(%w[a b c]).all_tiles.count { |tile| tile.name == 'OE5' }).to eq(1)
    end
  end

  describe 'faded out-of-play land on scenario maps' do
    def column_of(hex)
      hex.id.match(/(\d+)/)[1].to_i
    end

    it 'draws out-of-play land on active boards from the real full map without adding it to gameplay' do
      game = new_game(%w[a b], klass: Engine::Game::G18OERUAHIT::Game)
      hexes_before = game.hexes.map(&:id)
      cities_before = game.cities.size
      ports_before = game.ports.keys.sort
      tiles_before = game.all_tiles.map(&:name)

      faded = game.map_faded_hexes
      present = game.hexes.map(&:id)
      london = faded.find { |hex| hex.id == 'M28' }
      base = new_game(%w[a b c])

      expect(faded.size).to eq(366)
      expect(faded.map(&:id) & present).to be_empty
      expect(faded.all? { |hex| %i[white yellow gray].include?(hex.tile.color) }).to be(true)
      expect(faded.any? { |hex| column_of(hex) < 46 }).to be(true)
      expect(faded.any? { |hex| column_of(hex) > 46 }).to be(true)
      expect(london).not_to be_nil
      expect(london.location_name).to eq('London')
      expect(london.tile.cities).not_to be_empty
      expect(london.tile.code).to eq(base.hex_by_id('M28').tile.code)
      expect(london.tile.icons.select { |icon| icon.name == 'offshore_docks' }.all?(&:hidden)).to be(true)
      expect(game.hex_by_id('M28')).to be_nil
      expect(game.hexes.map(&:id)).to eq(hexes_before)
      expect(game.cities.size).to eq(cities_before)
      expect(game.ports.keys.sort).to eq(ports_before)
      expect(game.all_tiles.map(&:name)).to eq(tiles_before)
    end

    it 'fades land only on the played board in one-board scenarios' do
      {
        Engine::Game::G18OEUKFR::Game => :west,
        Engine::Game::G18OEUKSP::Game => :west,
        Engine::Game::G18OEFRSP::Game => :west,
        Engine::Game::G18OEUKFRSP::Game => :west,
        Engine::Game::G18OERUAH::Game => :east,
      }.each do |klass, board|
        game = new_game(%w[a b], klass: klass)
        range = Engine::Game::G18OE::Map::MAP_BOARD_COLUMNS.fetch(board)
        columns = game.map_faded_hexes.map { |hex| column_of(hex) }

        expect(klass::MAP_BOARDS).to eq([board])
        expect(columns).not_to be_empty
        expect(columns.min).to be >= range.min
        expect(columns.max).to be <= range.max
      end
    end

    it 'leaves the full game exactly as it is' do
      base = new_game(%w[a b c])

      expect(base.map_faded_hexes).to eq([])
      expect(base.hexes.size).to eq(1492)
      expect(base.game_hexes).to eq(Engine::Game::G18OE::Map::HEXES)
      expect(base.hexes.none? do |hex|
        hex.tile.icons.any?(&:hidden) || hex.tile.paths.any?(&:hidden)
      end).to be(true)
    end
  end

  describe 'out-of-play port and ferry graphics' do
    def ferry_color
      Engine::Game::G18OE::Map::FERRY_TRACK_COLOR
    end

    def hidden_names(hex)
      hex.tile.icons.select(&:hidden).map(&:name)
    end

    def visible_names(hex)
      hex.tile.icons.reject(&:hidden).map(&:name)
    end

    def ferry_paths(hex)
      hex.tile.paths.select { |path| path.color == ferry_color }
    end

    it 'hides out-of-play port symbols, stubs and ferry lines in UK-France' do
      game = new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game)
      game.map_faded_hexes

      expect(game.hex_by_id('AA20')).to be_nil
      expect(hidden_names(game.hex_by_id('AB21'))).to include('private_port')
      expect(ferry_paths(game.hex_by_id('AB21')).all?(&:hidden)).to be(true)
      expect(game.hex_by_id('AE8').tile.paths.select(&:terminal).all?(&:hidden)).to be(true)

      expect(visible_names(game.hex_by_id('I22'))).to include('private_port', 'public_port')
      expect(ferry_paths(game.hex_by_id('I22')).none?(&:hidden)).to be(true)
      expect(visible_names(game.hex_by_id('K16'))).to include('private_port')
      expect(game.hex_by_id('K16').tile.paths.select(&:terminal).none?(&:hidden)).to be(true)
    end

    it 'hides an out-of-play ferry line and its ferry icons, but keeps an in-play one' do
      game = new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game)
      game.map_faded_hexes

      expect(ferry_paths(game.hex_by_id('N29')).none?(&:hidden)).to be(true)
      expect(visible_names(game.hex_by_id('N29'))).to include('ferry_0')
      expect(ferry_paths(game.hex_by_id('AG42')).all?(&:hidden)).to be(true)
      expect(hidden_names(game.hex_by_id('AG46'))).to include('ferry_1')
    end

    it 'hides offshore port graphics when the land port is out of play and keeps them when it is in play' do
      spain_italy = new_game(%w[a b], klass: Engine::Game::G18OESPIT::Game)
      spain_italy.map_faded_hexes
      uk_france = new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game)
      uk_france.map_faded_hexes

      expect(spain_italy.hex_by_id('F25')).to be_nil
      expect(hidden_names(spain_italy.hex_by_id('E20'))).to include('offshore_terminal', 'public_port')
      expect(visible_names(uk_france.hex_by_id('M32'))).to include('offshore_terminal', 'public_port')
    end

    it 'keeps the sea-side graphics of a placed red-zone tile port that is still in play' do
      france_spain = new_game(%w[a b], klass: Engine::Game::G18OEFRSP::Game)
      france_spain.map_faded_hexes
      russia_scandinavia = new_game(%w[a b], klass: Engine::Game::G18OERUSC::Game)
      russia_scandinavia.map_faded_hexes

      expect(visible_names(france_spain.hex_by_id('M32'))).to include('offshore_terminal', 'public_port')
      expect(hidden_names(russia_scandinavia.hex_by_id('M32'))).to include('offshore_terminal', 'public_port')
    end
  end
end
