# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1812::Game do
  describe 'private company tile lays' do
    let(:game) { described_class.new(%w[a b c d]) }
    let(:company) { game.companies.find { |c| c.all_abilities.find { |a| a.type == :tile_lay } } }
    let(:ability) { company.all_abilities.find { |a| a.type == :tile_lay } }

    before { company.owner = game.corporations.first }

    def lay_yellow_tile(hex_id)
      game.hex_by_id(hex_id).tile = Engine::Tile.for('7')
    end

    def tile_lay_ability
      game.abilities(company, :tile_lay, time: 'any')
    end

    it 'are available while one of their hexes has no tile' do
      ability.hexes[0...-1].each { |hex_id| lay_yellow_tile(hex_id) }

      expect(tile_lay_ability).to eq(ability)
    end

    it 'are unavailable once all of their hexes have tiles' do
      ability.hexes.each { |hex_id| lay_yellow_tile(hex_id) }

      expect(tile_lay_ability).to be_nil
    end
  end
end
