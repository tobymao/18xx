# frozen_string_literal: true

require 'spec_helper'
require 'view/game/buy_sell_shares'

describe View::Game::BuySellShares, '21Moon' do
  let(:game) do
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, '21Moon', '21Moon_game_end_bankrupt.json')))
    Engine::Game.load(data, at_action: 224)
  end
  let(:nodes) { [] }

  it 'does not offer the Tunnel Company exchange in a Corporate Round' do
    tc = game.company_by_id('TC')
    tc.owner = game.corporation_by_id('HMQ')

    component = described_class.new(nil, game: game, corporation: game.corporation_by_id('KR'))
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    component.render

    exchange_prefixes = nodes.select { |tag, _, _| tag == View::Game::Button::BuyShare }
                             .map { |_, props, _| props[:prefix] }
    expect(exchange_prefixes).not_to include('Exchange TC for ')
  end
end
