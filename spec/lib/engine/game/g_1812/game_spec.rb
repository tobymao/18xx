# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1812::Game do
  describe 'private company tile lays' do
    let(:game) { described_class.new(%w[a b c d]) }
    let(:company) { game.companies.find { |c| c.all_abilities.find { |a| a.type == :tile_lay } } }
    let(:ability) { company.all_abilities.find { |a| a.type == :tile_lay } }
    let(:other_company) { game.companies.find { |c| c.all_abilities.none? { |a| a.type == :tile_lay } } }

    before { company.owner = game.corporations.first }

    def lay_yellow_tile(hex_id)
      game.hex_by_id(hex_id).tile = Engine::Tile.for('7')
    end

    def tile_lay_ability
      game.abilities(company, :tile_lay, time: 'any')
    end

    def can_lay?(hex_id, tile_name, selected_company)
      from = game.hex_by_id(hex_id).tile
      game.upgrades_to_correct_color?(from, Engine::Tile.for(tile_name), selected_company: selected_company)
    end

    it 'are available while one of their hexes has no tile' do
      ability.hexes[0...-1].each { |hex_id| lay_yellow_tile(hex_id) }

      expect(tile_lay_ability).to eq(ability)
    end

    it 'are unavailable once all of their hexes have tiles' do
      ability.hexes.each { |hex_id| lay_yellow_tile(hex_id) }

      expect(tile_lay_ability).to be_nil
    end

    it 'can lay a yellow tile in one of their empty hexes' do
      hex_id = ability.hexes.first

      expect(can_lay?(hex_id, '7', company)).to be(true)
    end

    it 'cannot upgrade a tile already laid in one of their hexes' do
      hex_id = ability.hexes.first
      lay_yellow_tile(hex_id)

      expect(can_lay?(hex_id, '14', company)).to be(false)
    end

    it 'do not restrict upgrades by other companies' do
      hex_id = ability.hexes.first
      lay_yellow_tile(hex_id)

      expect(can_lay?(hex_id, '14', other_company)).to be(true)
    end
  end
end
