# frozen_string_literal: true

require_relative 'helpers'
require 'engine/auto_router'

describe 'G1833NE interconnection bonuses' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporations.first }
  let(:other_corporation) { game.corporations.last }
  let(:ogdensburg) { game.company_by_id('P4') }

  before do
    lay_track!(
      [%w[B3 G22], %w[A6 G22], %w[G22 H17]],
      'B3' => 'city=revenue:30', 'A6' => 'offboard=revenue:10', 'C12' => 'city=revenue:20',
      'E20' => 'city=revenue:20', 'G22' => 'city=revenue:30', 'H17' => 'city=revenue:20'
    )
    token!('B3', corporation)
  end

  it 'pays the Montreal to Boston bonus for an extension ending in Boston' do
    route = route_through(buy_train!(corporation, '2'), 'B3', 'C12', 'E20', 'G22')

    expect(route.revenue).to eq(30 + 20 + 70)
    expect(route.revenue_str).to eq('B3-C12-(E20)-(G22) (Montreal to Boston interconnection bonus $70)')
  end

  it 'pays no direct bonus for a location only the extension reaches' do
    route = route_through(buy_train!(corporation, '2'), 'B3', 'C12', 'E20', 'G22')

    expect(game.direct_connection_bonuses(route, route.visited_stops)).to be_empty
  end

  it 'rejects an extension that does not end at an interconnection destination' do
    route = route_through(buy_train!(corporation, '2'), 'B3', 'C12', 'E20')

    expect { route.revenue }.to raise_error(Engine::GameError, /interconnection extension/)
  end

  it 'requires the train to run from the origin before the extension starts' do
    token!('H17', corporation)
    route = route_through(buy_train!(corporation, '2'), 'H17', 'G22', 'E20', 'C12', 'B3')

    expect { route.revenue }.to raise_error(Engine::RouteTooLong, /too many stops/)
  end

  it 'auto-routes a longer extension when the corporation has a token at both ends' do
    token!('G22', corporation)
    train = buy_train!(corporation, '2')
    routes, = Engine::AutoRouter.new(game).path([train], corporation)

    expect(routes[train].map(&:revenue).max).to eq(30 + 20 + 70)
  end

  it 'finds the main run only once, even when the auto-router recalculates the revenue' do
    route = route_through(buy_train!(corporation, '2'), 'B3', 'C12', 'E20', 'G22')

    expect(game).to receive(:find_main_run).with(route).once.and_call_original
    route.revenue
    route.clear_cache!(only_routes: true)
    expect(route.revenue).to eq(30 + 20 + 70)
  end

  it 'pays the Phase III value of the Montreal to Boston bonus' do
    advance_phase!('III')
    route = route_through(buy_train!(corporation, '3+3'), 'B3', 'C12', 'E20', 'G22')

    expect(route.revenue).to eq(30 + 20 + 20 + 90)
  end

  it 'lets an extension pass through a blocked city' do
    token!('E20', other_corporation)
    route = route_through(buy_train!(corporation, '2'), 'B3', 'C12', 'E20', 'G22')

    expect(route.revenue).to eq(30 + 20 + 70)
  end

  it 'lets a route be drawn past a blocked city' do
    token!('E20', other_corporation)

    expect(game.graph.reachable_hexes(corporation)).not_to include(hex('G22'))
    expect(game.extension_graph.reachable_hexes(corporation)).to include(hex('G22'))
  end

  it 'ends the main run at a blocked city and extends past it' do
    token!('E20', other_corporation)
    route = route_through(buy_train!(corporation, '3/5'), 'B3', 'C12', 'E20', 'G22')

    expect(route.revenue).to eq(30 + 20 + 20 + 70)
    expect(route.revenue_str).to eq('B3-C12-E20-(G22) (Montreal to Boston interconnection bonus $70)')
  end

  it 'doubles the Ogdensburg to Boston bonus for the owner of the Ogdensburg RR' do
    ogdensburg.owner = corporation
    route = route_through(buy_train!(corporation, '2'), 'A6', 'C12', 'E20', 'G22')

    expect(route.revenue).to eq(10 + 20 + 80)
  end

  it 'pays the Boston to Ogdensburg bonus' do
    token!('G22', corporation)
    route = route_through(buy_train!(corporation, '2'), 'G22', 'E20', 'C12', 'A6')

    expect(route.revenue_str).to eq('G22-E20-(C12)-(A6) (Boston to Ogdensburg interconnection bonus $30)')
  end

  it 'does not double the Boston to Ogdensburg bonus for the owner of the Ogdensburg RR' do
    token!('G22', corporation)
    ogdensburg.owner = corporation
    route = route_through(buy_train!(corporation, '2'), 'G22', 'E20', 'C12', 'A6')
    boston_to_ogdensburg = game.class::INTERCONNECTION_BONUSES.find { |bonus| bonus[:pair] == ['Boston', 'Ogdensburg RR'] }

    expect(game.bonus_value(boston_to_ogdensburg, route)).to eq(30)
  end

  it 'extends from the end that pays the most in total, whichever end is drawn first' do
    token!('C12', corporation)
    token!('G22', corporation)
    train = buy_train!(corporation, '2')

    expect(route_through(train, 'A6', 'C12', 'E20', 'G22').revenue).to eq(30 + 20 + 30)
    expect(route_through(train, 'G22', 'E20', 'C12', 'A6').revenue).to eq(30 + 20 + 30)
  end

  it 'pays only the best bonus when the train runs from two origins' do
    route = route_through(buy_train!(corporation, '2'), 'B3', 'C12', 'E20', 'G22')
    run = [stop('A6'), stop('B3'), stop('C12')]

    expect(game.interconnection_bonuses(route, run, [stop('G22')])).to eq([['Montreal to Boston interconnection bonus', 70]])
  end

  it 'pays no bonus from an origin that the train skips off the end of its route' do
    token!('E20', other_corporation)
    route = route_through(buy_train!(corporation, '3/5'), 'B3', 'C12', 'E20', 'G22')

    expect(game.revenue_for(route, [stop('B3'), stop('C12')])).to eq(30 + 20 + 70)
    expect(game.revenue_for(route, [stop('C12'), stop('E20')])).to eq(20 + 20)
  end

  it 'shows no extension on a route without a token' do
    route = route_through(buy_train!(corporation, '2'), 'G22', 'E20')

    expect(route.revenue_str).to eq('E20-G22')
  end

  it 'pays the rulebook example of Troy to Fitchburg extended to Boston' do
    lay_track!(
      [%w[B17 E20], %w[E20 G22]],
      'B17' => 'offboard=revenue:30', 'D19' => 'town=revenue:10', 'E20' => 'city=revenue:30', 'G22' => 'city=revenue:30'
    )
    token!('E20', corporation)
    route = route_through(buy_train!(corporation, '2+1'), 'B17', 'D19', 'E20', 'G22')

    expect(route.revenue).to eq(30 + 10 + 30 + 50)
  end
end
