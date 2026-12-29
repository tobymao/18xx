# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'view/game/stock_market'

describe View::Game::StockMarket do
  def render_market(game)
    component = described_class.new(nil, game: game, show_bank: false)
    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
    allow(component).to receive_messages(setting_for: nil, token_props: {})
    component.render
  end

  it 'leaves the rows of a 2D market unchanged' do
    game = Engine::Game::G1830::Game.new(%w[a b c], seed: 1)

    expect { 2.times { render_market(game) } }.not_to(change { game.stock_market.market.map(&:dup) })
  end

  it 'lets 18Uruguay nationalize after the market has been shown' do
    data = JSON.parse(File.read('spec/fixtures/18Uruguay/18Uruguay_game_end_nationalized.json'))
    game = Engine::Game.load(data, at_action: 541)
    render_market(game)
    game.process_action(data['actions'].find { |action| action['id'] == 542 })

    expect(game.exception).to be_nil
    expect(game.last_processed_action).to eq(542)
  end
end
