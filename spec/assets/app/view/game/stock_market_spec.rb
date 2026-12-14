# frozen_string_literal: true

require 'spec_helper'
require 'view/game/stock_market'

describe View::Game::StockMarket do
  let(:players) { %w[Alice Bob Carol] }
  let(:component) { described_class.new(nil, game: game, show_bank: false) }

  def cell_widths(node, found = [])
    return found unless node.is_a?(Array)

    _tag, props, = node
    found << props.dig(:style, :width) if props.is_a?(Hash)
    node.each { |part| cell_widths(part, found) }
    found
  end

  before do
    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
    allow(component).to receive(:color_for).and_return('black')
    allow(component).to receive(:setting_for).and_return(nil)
  end

  context 'with a game using normal size market cells' do
    let(:game) { Engine::Game::G1889::Game.new(players, seed: 1) }

    it 'draws normal size cells' do
      widths = cell_widths(component.render)

      expect(widths).to include('40px')
      expect(widths).not_to include('65px')
    end
  end

  context 'with a game using large market cells' do
    let(:game) { Engine::Game::G18ZOOMapA::Game.new(players, seed: 1) }

    it 'draws cells 50% larger' do
      widths = cell_widths(component.render)

      expect(widths).to include('65px')
      expect(widths).not_to include('40px')
    end
  end
end
