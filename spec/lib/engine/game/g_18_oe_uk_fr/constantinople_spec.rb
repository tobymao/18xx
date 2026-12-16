# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE UK-France Constantinople port (PB 6.1.5)' do
  include G18OESpecHelpers

  let(:game) { new_game(klass: Engine::Game::G18OEUKFR::Game) }

  it 'is a public port whose own sea zone counts as two' do
    expect(game.ports['AE46']).to eq(0 => { port: :public, sea_zones: 2 })
  end

  it 'is three sea zones from Marseille' do
    expect(game.port_distance(['X33', 5], ['AE46', 0])).to eq(3)
  end

  it 'is two sea zones from a port on the Tyrrhenian coast' do
    expect(game.port_distance(['AG40', 3], ['AE46', 0])).to eq(2)
  end

  it 'is two sea zones from the Tyrrhenian coast in either direction' do
    expect(game.port_distance(['AE46', 0], ['AG40', 3])).to eq(2)
  end

  it 'is reachable in the sea network of a corporation tokened in Marseille, costing three sea zones' do
    corporation = game.corporations.find { |c| c.type == :regional }
    city = game.hex_by_id('X33').tile.cities.first
    city.place_token(corporation, corporation.next_token, free: true, check_tokenable: false)
    game.graph.clear
    network = game.graph.sea_connectivity(corporation)
    zone_cost = Engine::Game::G18OE::SeaConnectivity::SEA_ZONE_WATER_DISTANCE
    expect(network.landings).to have_key(game.hex_by_id('AE46'))
    expect(network.anchor_costs(game.hex_by_id('AE46'))[0]).to eq(3 * zone_cost)
  end

  it 'costs one more sea zone than another Tyrrhenian port in the sea network' do
    corporation = game.corporations.find { |c| c.type == :regional }
    city = game.hex_by_id('X33').tile.cities.first
    city.place_token(corporation, corporation.next_token, free: true, check_tokenable: false)
    game.graph.clear
    network = game.graph.sea_connectivity(corporation)
    expect(network.anchor_costs(game.hex_by_id('AE46'))[0] - network.anchor_costs(game.hex_by_id('AG40'))[3])
      .to eq(Engine::Game::G18OE::SeaConnectivity::SEA_ZONE_WATER_DISTANCE)
  end

  it 'leaves the base game ports unchanged' do
    base = new_game
    expect(base.ports).to equal(Engine::Game::G18OE::Game::PORTS)
    expect(base.port_distance(['X33', 5], ['AG40', 3])).to eq(2)
  end
end
