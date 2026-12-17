# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1873::Game do
  it 'records MHE automatic dividends as payouts' do
    game = Engine::Game.load('public/fixtures/1873/1873_game_end_stock_market.json')
    mhe = game.corporation_by_id('MHE')

    expect(mhe.operating_history).not_to be_empty
    expect(mhe.operating_history.values.map(&:dividend_kind).uniq).to eq(['payout'])
  end

  it 'never builds route chains over state railway (broad gauge) track' do
    game = Engine::Game.load('public/fixtures/1873/1873_game_end_stock_market.json')
    train = game.depot.trains.first
    route = Engine::Route.new(game, game.phase, train)
    nodes = game.hexes.flat_map { |hex| hex.tile.nodes }

    chain_paths = nodes.combination(2).flat_map do |a, b|
      route.get_node_chains(a, b).flat_map { |chain| chain[:paths] }
    end

    expect(chain_paths.map(&:track)).not_to include(:broad)
  end

  it 'records independent mine dividends as half paid' do
    game = Engine::Game.load('public/fixtures/1873/1873_game_end_stock_market.json')
    mine = game.minors.find { |minor| !minor.operating_history.empty? }

    expect(mine.operating_history.values.map(&:dividend_kind).uniq).to eq(['half'])
  end
end
