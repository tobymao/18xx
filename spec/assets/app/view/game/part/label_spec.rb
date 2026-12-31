# frozen_string_literal: true

require './spec/spec_helper'
require 'view/game/part/label'

module View
  module Game
    module Part
      describe Label do
        def render_text_attrs(label)
          tile = Engine::Tile.from_code('7ore10', :yellow, 'offboard=revenue:10,hide:1;path=a:0,b:1;label=⚒️')
          Engine::Hex.new('A1', layout: :pointy, tile: tile)
          component = described_class.new(nil, tile: tile, label: Engine::Part::Label.new(label), region_use: Hash.new(0))
          rendered = []
          allow(component).to receive(:h) do |*args|
            rendered << args
            args
          end
          component.load_from_tile
          component.render_part
          rendered.find { |args| args.first == 'text.tile__text' }[1][:attrs]
        end

        it 'removes inherited stroke from emoji labels' do
          ['⚒️', '🛢️', '⛏️', '⛏️⚒️'].each do |label|
            expect(render_text_attrs(label)).to eq(transform: 'scale(1.5)', stroke: 'none')
          end
        end

        it 'leaves ordinary labels unchanged' do
          %w[OO NY B Z Å].each do |label|
            expect(render_text_attrs(label)).to eq(transform: 'scale(1.5)')
          end
        end
      end
    end
  end
end
