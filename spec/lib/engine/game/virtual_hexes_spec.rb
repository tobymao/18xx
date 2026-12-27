# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/virtual_hexes'

describe Engine::Game::VirtualHexes do
  let(:tile) { 'path=a:5,b:1' }
  let(:links) { { 'Z1' => { tile: tile, neighbors: { 5 => 'D3', 1 => 'J3' } } } }
  let(:game) do
    config = links
    Class.new(Engine.game_by_title('1889')) do
      include Engine::Game::VirtualHexes

      const_set(:VIRTUAL_HEXES, config)
      const_set(:LOCATION_NAMES, { 'Z1' => 'Pass', 'Z3' => 'Pass' })
    end.new(%w[A B C])
  end
  let(:link) { game.hex_by_id('Z1') }

  def run(distance)
    cities = { 'D3' => 2, 'J3' => 4 }.map do |id, edge|
      station = Engine::Tile.from_code(id, :yellow, "city=revenue:20;path=a:#{edge},b:_0")
      game.hex_by_id(id).lay(station)
      station.cities.first
    end
    train = game.trains.find { |t| t.distance == distance }
    train.owner = game.corporations.first
    cities.first.place_token(train.owner, train.owner.tokens.first, free: true, check_tokenable: false)
    route = Engine::Route.new(game, game.phase, train)
    [cities.first, *link.tile.nodes, cities.last].each { |node| route.touch_node(node) }
    route
  end

  it 'joins the edges without a stop on plain track' do
    route = run(2)
    expect(route.visited_stops.size).to eq(2)
    expect(route.paths.map(&:hex)).to include(link)
    expect(route.revenue).to eq(40)
  end

  it 'hides the hex and skips automatic neighbors even when the coordinates are adjacent' do
    links['Z3'] = { tile: 'path=a:2,b:5', neighbors: {} }
    expect(link).to have_attributes(empty: true, ignore_for_axes: true)
    expect(link.all_neighbors).to eq(5 => game.hex_by_id('D3'), 1 => game.hex_by_id('J3'))
    expect(game.hex_by_id('Z3').all_neighbors).to be_empty
    expect(game.hex_neighbor(link, 0)).to be_nil
    expect(game.hex_neighbor(link, 5)).to equal(game.hex_by_id('D3'))
  end

  it 'rejects a connection with no exit on the tile' do
    links['Z1'][:neighbors][0] = 'D3'
    expect { game }.to raise_error(Engine::GameError, /Invalid connection/)
  end

  it 'rejects IDs already on the map' do
    links['D3'] = links.delete('Z1')
    expect { game }.to raise_error(Engine::GameError, /Duplicate hex/)
  end

  context 'with a zero-revenue town' do
    let(:tile) { 'town=revenue:0;path=a:5,b:_0;path=a:1,b:_0' }

    it 'counts the town against the train limit' do
      expect { run(2).revenue }.to raise_error(Engine::RouteTooLong)
    end

    it 'adds a stop without increasing revenue' do
      route = run(3)
      expect(route.visited_stops[1]).to eq(link.tile.towns.first)
      expect(route.revenue).to eq(40)
    end
  end

  context 'with a city' do
    let(:tile) { 'city=revenue:30,slots:2;path=a:5,b:_0;path=a:1,b:_0' }

    it 'keeps separate city IDs when locations have the same display name' do
      links['Z3'] = { tile: tile, neighbors: {} }
      cities = %w[Z1 Z3].map { |id| game.hex_by_id(id).tile.cities.first }
      cities.each { |city| expect(game.city_by_id(city.id)).to equal(city) }
    end

    it 'registers the city, its slots and revenue like any other city' do
      route = run(3)
      city = link.tile.cities.first
      expect(game.city_by_id(city.id)).to equal(city)
      expect(city.normal_slots).to eq(2)
      expect(route.visited_stops[1]).to eq(city)
      expect(route.revenue).to eq(70)
    end
  end
end
