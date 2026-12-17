# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE scenario framework' do
  include G18OESpecHelpers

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
