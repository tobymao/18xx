# frozen_string_literal: true

require './spec/spec_helper'
require 'view/game/tile'
require 'view/game/part/icons'

module View
  module Game
    describe Tile do
      def rendered_labels(code)
        tile = Engine::Tile.from_code('test', :yellow, code)
        Engine::Hex.new('A1', layout: :pointy, tile: tile)
        component = described_class.new(nil, tile: tile)
        labels = []
        allow(component).to receive(:h) do |part, **props|
          labels << props[:label].to_s if part == Part::Label
        end
        component.render
        labels
      end

      it 'draws a label' do
        expect(rendered_labels('path=a:0,b:3;label=X')).to eq(['X'])
      end

      it 'does not draw a hidden label' do
        expect(rendered_labels('path=a:0,b:3;label=label:X,hide:1')).to be_empty
      end
    end
  end
end
