# frozen_string_literal: true

require 'spec_helper'
require 'view/game/stock_market'

describe View::Game::StockMarket do
  let(:large_cells) { false }
  let(:component) { described_class.new(nil, game: game, show_bank: false) }

  def nodes(node, found = [])
    return found unless node.is_a?(Array)

    found << node if node[1].is_a?(Hash)
    node.each { |part| nodes(part, found) }
    found
  end

  def toggle_buttons(rendered)
    nodes(rendered).select { |tag, _props, text| tag == 'button.small' && text.to_s.start_with?('Large Cells') }
  end

  def cell_widths(rendered)
    nodes(rendered).filter_map { |_tag, props, _children| props.dig(:style, :width) }
  end

  before do
    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
    allow(component).to receive(:color_for).and_return('black')
    allow(component).to receive(:setting_for).and_return(nil)
    allow(component).to receive(:setting_for).with(:large_market_cells, game).and_return(large_cells)
  end

  context 'with a 2D market' do
    let(:game) { Engine::Game::G1889::Game.new(%w[Alice Bob Carol], seed: 1) }

    it 'shows the Large Cells toggle' do
      expect(toggle_buttons(component.render).size).to eq(1)
    end

    it 'draws normal size cells by default' do
      expect(cell_widths(component.render)).to include('40px')
    end

    context 'with large cells on' do
      let(:large_cells) { true }

      it 'draws cells 50% larger' do
        widths = cell_widths(component.render)

        expect(widths).to include('65px')
        expect(widths).not_to include('40px')
      end
    end
  end

  context 'with a 1D market' do
    let(:game) { Engine::Game::G1846::Game.new(%w[Alice Bob Carol], seed: 1) }
    let(:large_cells) { true }

    it 'does not show the Large Cells toggle' do
      expect(toggle_buttons(component.render)).to be_empty
    end
  end
end
