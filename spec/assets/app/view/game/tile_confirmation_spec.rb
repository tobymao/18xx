# frozen_string_literal: true

require 'spec_helper'
require 'view/game/tile_confirmation'

describe View::Game::TileConfirmation do
  def render_nodes(zoom)
    component = described_class.new(nil, game: nil, tile_selector: nil, zoom: zoom)
    allow(component).to receive(:default_for).and_return('green')
    allow(component).to receive(:confirm_click).and_return(-> {})
    nodes = []
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      nodes << [tag, props, children]
      [tag, props, children]
    end
    component.render
    nodes
  end

  def button_style(nodes)
    nodes.find { |tag, _, _| tag == 'button.no_margin' }[1][:style]
  end

  def grid_style(nodes)
    nodes.find { |tag, _, _| tag == :div }[1][:style]
  end

  it 'keeps the original button size at 100% zoom' do
    nodes = render_nodes(1)

    expect(button_style(nodes)).to include(fontSize: '35px', padding: '6px 2px 8px 2px', lineHeight: '1rem')
    expect(grid_style(nodes)).to include(left: '-38px', top: '-68px', gridGap: '5px')
  end

  it 'scales the buttons and their offset with the map zoom' do
    nodes = render_nodes(0.5)

    expect(button_style(nodes)).to include(fontSize: '17.5px', padding: '3.0px 1.0px 4.0px 1.0px',
                                           lineHeight: '0.5rem', borderRadius: '2.5px')
    expect(grid_style(nodes)).to include(left: '-19.0px', top: '-34.0px', gridGap: '2.5px')
  end
end
