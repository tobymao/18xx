# frozen_string_literal: true

require './spec/spec_helper'

require 'view/game/part/location_name'

module View
  module Game
    module Part
      describe LocationName do
        describe '#name_segments' do
          {
            'Charleroi & Connellsville' => ['Charleroi &', 'Connellsville'],
            'Chicago Connections' => %w[Chicago Connections],
            'Delmarva Peninsula' => %w[Delmarva Peninsula],
            'Dunkirk & Buffalo' => ['Dunkirk &', 'Buffalo'],
            'Harrisburg' => ['Harrisburg'],
            'New Haven & Hartford' => ['New Haven', '& Hartford'],
            'New York & Newark' => ['New York', '& Newark'],
            'New York' => ['New York'],
            'Philadelphia & Trenton' => ['Philadelphia', '& Trenton'],
            'Ritsurin Kouen' => %w[Ritsurin Kouen],
            'West Virginia Coal' => ['West Virginia', 'Coal'],
          }.each do |name, expected|
            it "returns #{expected} for input \"#{name}\"" do
              actual = described_class.name_segments(name)
              expect(actual).to eq(expected)
            end
          end
        end

        describe '#preferred_render_locations' do
          let(:name) { "Melville & Fort Qu'Appelle" }

          def location_name_for(code, rotation: 0, name: self.name, location_name_locs: nil)
            opts = { location_name: name }
            opts[:location_name_locs] = location_name_locs if location_name_locs
            tile = Engine::Tile.from_code('2', :yellow, code, **opts)
            Engine::Hex.new('I11', layout: :flat, location_name: name, tile: tile)
            tile.rotate!(rotation)
            component = described_class.new(nil, tile: tile, region_use: {})
            component.load_from_tile
            component
          end

          let(:two_towns) do
            'town=revenue:10;town=revenue:10;path=a:0,b:_0;path=a:_0,b:3;path=a:1,b:_1;path=a:_1,b:2'
          end

          it 'does not place the name above center over a top-edge stop' do
            component = location_name_for(two_towns)
            expect(component.preferred_render_locations).not_to include(component.send(:l_up40))
          end

          it 'does not place the name below center over a bottom-edge stop' do
            code = 'town=revenue:10;town=revenue:10;path=a:0,b:_0;path=a:_0,b:3;path=a:2,b:_1;path=a:_1,b:4'
            component = location_name_for(code)
            expect(component.preferred_render_locations).not_to include(component.send(:l_down40))
          end

          it 'keeps the locations above and below center when no stop is on those edges' do
            component = location_name_for(two_towns, rotation: 2)
            locations = component.preferred_render_locations
            expect(locations).to include(component.send(:l_up40), component.send(:l_down40))
          end

          it 'uses a configured location name position for the tile rotation' do
            code = 'city=revenue:30;city=revenue:30,slots:2;path=a:0,b:_1;path=a:1,b:_1;path=a:2,b:_0;path=a:3,b:_0'
            component = location_name_for(code, name: 'Montréal', location_name_locs: { 0 => :center })
            expect(component.preferred_render_locations).to eq([component.send(:l_center)])

            component = location_name_for(code, rotation: 5, name: 'Montréal', location_name_locs: { 5 => :top })
            expect(component.preferred_render_locations).to eq([component.send(:l_top)])
          end
        end
      end
    end
  end
end
