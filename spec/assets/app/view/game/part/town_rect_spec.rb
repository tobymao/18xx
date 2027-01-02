# frozen_string_literal: true

require './spec/spec_helper'
require 'view/game/part/town_rect'

module View
  module Game
    module Part
      describe TownRect do
        let(:game) { Engine::Game::G18Ireland::Game.new(%w[a b c], seed: 1) }

        def render_revenue(tile, rotation, town: tile.towns.first, layout: :flat)
          tile.rotate!(rotation)
          tile.hex = Engine::Hex.new('A1', layout: layout, tile: tile)
          region_use = Hash.new(0)
          town_rect = described_class.new(nil, tile: tile, town: town, show_revenue: true, region_use: region_use)
          rendered = []
          allow(town_rect).to receive(:h) do |*args|
            rendered << args
            args
          end
          town_rect.load_from_tile
          town_rect.render_revenue
          revenue = find_revenue(rendered)
          transform = if revenue.first == SingleRevenue
                        revenue.last[:transform]
                      else
                        revenue[1][:attrs][:transform]
                      end
          rotation_value = transform[/rotate\(([-\d.]+)\)/, 1].to_f
          [-rotation_value % 360, region_use]
        end

        def find_revenue(value)
          return unless value.is_a?(Array)
          return value if [SingleRevenue, 'text.tile__text'].include?(value.first)

          value.each do |item|
            found = find_revenue(item)
            return found if found
          end
          nil
        end

        {
          'IR7' => [0, 60, 120, 180, 240, 300],
          'IR8' => [150, 210, 270, 330, 30, 90],
        }.each do |tile_name, expected_angles|
          it "places the #{tile_name} town revenue away from the city in every rotation" do
            tile = game.tile_by_id("#{tile_name}-0")
            angles = (0..5).map { |rotation| render_revenue(tile, rotation).first }

            expect(angles).to eq(expected_angles)
          end
        end

        it 'reserves only the center regions for IR7' do
          tile = game.tile_by_id('IR7-0')
          (0..5).each do |rotation|
            _, regions = render_revenue(tile, rotation)

            expect(regions.keys).to match_array(Base::CENTER)
            expect(regions.values.uniq).to eq([1])
          end
        end

        it 'reserves the gentle edge region for IR8' do
          tile = game.tile_by_id('IR8-0')
          edge_regions = [13, 6, 2, 10, 17, 21]
          (0..5).each do |rotation|
            _, regions = render_revenue(tile, rotation)

            expect(regions.keys).to match_array(Base::CENTER + [edge_regions[rotation]])
            expect(regions.values.uniq).to eq([1])
          end
        end

        it 'keeps the sharp town revenue on 1835 C5 unchanged' do
          game_1835 = Engine::Game::G1835::Game.new(%w[a b c], seed: 1)
          tile = game_1835.hex_by_id('C5').tile
          angle, = render_revenue(tile, 0, town: tile.towns.last, layout: game_1835.class::LAYOUT)

          expect(angle).to eq(240)
        end

        it 'keeps the L97 town revenue clear of the halt symbol in rotation 3' do
          game_18esp = Engine::Game::G18ESP::Game.new(%w[a b c], seed: 1)
          tile = game_18esp.tile_by_id('L97-0')
          halt_angle, = render_revenue(tile, 3, town: tile.towns.first, layout: game_18esp.class::LAYOUT)
          town_angle, = render_revenue(tile, 3, town: tile.towns.last, layout: game_18esp.class::LAYOUT)

          expect([halt_angle, town_angle]).to eq([330, 180])
        end

        it 'places the 1894 Arlon revenue on the side of the straight track away from the curves' do
          game_1894 = Engine::Game::G1894::Game.new(%w[a b c], seed: 1)
          tile = game_1894.hex_by_id('I16').tile
          angle, = render_revenue(tile, 0, layout: game_1894.class::LAYOUT)

          expect(angle).to eq(50)
        end
      end
    end
  end
end
