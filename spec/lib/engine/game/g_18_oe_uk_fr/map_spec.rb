# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::G18OEUKFR::Game do
    let(:game) { described_class.new(%w[a b c]) }
    let(:base_hexes) do
      Game::G18OE::Map::HEXES.flat_map do |_color, groups|
        groups.flat_map { |coords, code| coords.map { |coord| [coord, code] } }
      end.to_h
    end
    let(:zones) { described_class::TRACK_RIGHTS_ZONES }
    let(:land) { zones.flat_map { |zone| described_class::NATIONAL_REGION_HEXES[zone] } }
    let(:red_zone) { described_class::RED_ZONE_TILES.keys }

    def code_of(hex)
      game.game_hexes.flat_map { |_color, groups| groups.to_a }.find { |coords, _| coords.include?(hex) }.last
    end

    it 'keeps every hex of the UK and France zones, including Alger' do
      expect(land - red_zone).to all(satisfy { |coord| game.hex_by_id(coord) })
      expect(game.hex_by_id('AF25').tile.offboards).not_to be_empty
    end

    it 'has no other-zone land hex except red hexes touching the kept seas' do
      other = (described_class::NATIONAL_REGION_HEXES.keys - zones).flat_map do |zone|
        described_class::NATIONAL_REGION_HEXES[zone]
      end
      other -= land
      other -= red_zone
      expect(other.select { |coord| game.hex_by_id(coord) && game.hex_by_id(coord).tile.color != :red }).to be_empty
    end

    it 'gives every kept hex outside the red zones its base tile code' do
      game.hexes.each do |hex|
        next if red_zone.include?(hex.id)

        expect(code_of(hex.id)).to eq(base_hexes.fetch(hex.id))
      end
    end

    it 'puts Madrid, Berlin and Constantinople on the board as red offboards with six exits' do
      { 'X23' => %w[Madrid A], 'P39' => %w[Berlin B], 'AE46' => %w[Constantinople C] }.each do |coord, (name, label)|
        hex = game.hex_by_id(coord)
        expect(hex.tile.color).to eq(:red)
        expect(hex.tile.paths.size).to eq(6)
        expect(hex.tile.label.to_s).to eq(label)
        expect(game.location_name(coord)).to eq(name)
      end
    end

    it 'keeps the red hexes touching the west-board sea and land' do
      expect(game.hex_by_id('N1')).not_to be_nil
      expect(game.hex_by_id('Z1')).not_to be_nil
      expect(game.hex_by_id('F87')).to be_nil
    end

    it 'has no blue hex east of the board seam' do
      blue = game.hexes.select { |hex| hex.tile.color == :blue }
      expect(blue).not_to be_empty
      expect(blue.map { |hex| hex.id.match(Engine::Hex::COORD_NUMBER)[1].to_i }.max).to be <= 46
    end
  end
end
