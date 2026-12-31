# frozen_string_literal: true

require_relative 'helpers'
require 'engine/auto_router'

describe 'G1833NE extension back to a location on the route' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporations.first }
  let(:boston) { hex('G22') }
  let(:montreal_to_boston) { %w[B3 B5 B7 B9 B11 C12 C14 C16 C18 D19 E20 F21 G22] }
  let(:boston_to_st_jean) { %w[G22 G20 G18 G16 F15 F13 F11 F9 E8 D7 D5 C4] }
  let(:st_jean_to_boston) { %w[C4 D3 E4 F5 F7 G8 G10 G12 G14 H15 H17 H19 H21 G22] }

  before do
    lay_track!(
      [montreal_to_boston, boston_to_st_jean, st_jean_to_boston].flat_map { |line| line.each_cons(2).to_a },
      'B3' => 'city=revenue:50', 'C4' => 'city=revenue:10', 'G22' => 'city=revenue:50'
    )
    lay_green_boston!
    token!('B3', corporation)
    advance_phase!('IV')
  end

  def lay_green_boston!
    first_station, second_station = [%w[F21 G20], %w[H21]].map.with_index do |neighbors, city|
      neighbors.map { |id| "path=a:#{boston.neighbors.key(hex(id))},b:_#{city}" }
    end
    cities = Array.new(2, 'city=revenue:50,groups:Boston')
    boston.lay(Engine::Tile.from_code('blank', :white, ''))
    boston.lay(Engine::Tile.from_code('Boston', :green, (cities + first_station + second_station).join(';')))
    game.clear_graph
  end

  def st_jean_route(train)
    first_station, second_station = boston.tile.cities
    route = Engine::Route.new(game, game.phase, train, routes: [])
    route.routes = [route]
    [stop('B3'), first_station, stop('C4'), second_station].each { |node| route.touch_node(node) }
    route
  end

  it 'pays the rulebook example of Montreal to Boston to St. Jean extended back to Boston' do
    route = st_jean_route(buy_train!(corporation, '3+3'))

    expect(route.revenue).to eq(50 + 50 + 10 + 290)
    expect(route.revenue_str).to include('B3-G22-C4-(G22)')
  end

  it 'extends back to Boston even when the train could run further' do
    expect(st_jean_route(buy_train!(corporation, '4/7')).revenue).to eq(50 + 50 + 10 + 290)
  end

  it 'is found by the auto-router' do
    train = buy_train!(corporation, '3+3')
    routes, = Engine::AutoRouter.new(game).path([train], corporation)

    expect(routes[train].map(&:revenue).max).to eq(50 + 50 + 10 + 290)
  end
end
