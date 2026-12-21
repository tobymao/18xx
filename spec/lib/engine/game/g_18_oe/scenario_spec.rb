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

    it 'says the scenario Pullman count on Minor M (PB 6.1.5)' do
      ability = scenario.corporation_by_id('M').abilities.first

      expect(ability.description).to include('3 Pullman cars')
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
end
