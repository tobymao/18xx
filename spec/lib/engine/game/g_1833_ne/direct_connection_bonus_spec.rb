# frozen_string_literal: true

require_relative 'helpers'

describe 'G1833NE direct connection bonuses' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporations.first }
  let(:ogdensburg) { game.company_by_id('P4') }

  before do
    lay_track!(
      [%w[A20 G22], %w[B3 G22], %w[A6 G22], %w[G22 H17]],
      'A20' => 'offboard=revenue:40', 'B3' => 'city=revenue:30', 'A6' => 'offboard=revenue:10',
      'G22' => 'city=revenue:30', 'G20' => 'town=revenue:10', 'G18' => 'town=revenue:10', 'H17' => 'city=revenue:20'
    )
    token!('G22', corporation)
  end

  it 'pays the Albany/Troy and Boston bonus in Phase I' do
    route = route_through(buy_train!(corporation, '2'), 'A20', 'G22')

    expect(route.revenue).to eq(70 + 100)
    expect(route.revenue_str).to eq('G22-A20 (Albany/Troy and Boston direct bonus $100)')
  end

  it 'counts a visited stop that the train does not pay for' do
    advance_phase!('II')
    route = route_through(buy_train!(corporation, '3/5'), 'A20', 'G22', 'G20', 'G18', 'H17')

    expect(route.stops).to contain_exactly(stop('A20'), stop('G22'), stop('H17'))
    expect(route.revenue).to eq(90 + 100)
  end

  it 'drops a bonus that is worth nothing in the current phase' do
    advance_phase!('III')
    route = route_through(buy_train!(corporation, '4/7'), 'A20', 'G22')

    expect(route.revenue_str).to eq('G22-A20')
  end

  it 'pays the Phase III value of the Montreal and Boston bonus' do
    advance_phase!('III')
    route = route_through(buy_train!(corporation, '4/7'), 'B3', 'G22')

    expect(route.revenue).to eq(60 + 200)
  end

  it 'pays a bonus shared by Albany and Troy once when the route reaches both' do
    route = route_through(buy_train!(corporation, '2'), 'A20', 'G22')
    run = [stop('A20'), stop('B17'), stop('G22')]

    expect(game.direct_connection_bonuses(route, run)).to eq([['Albany/Troy and Boston direct bonus', 100]])
  end

  it 'pays no bonus for a route that reaches only one end' do
    route = route_through(buy_train!(corporation, '2'), 'G22', 'G20')

    expect(route.revenue).to eq(40)
    expect(route.revenue_str).to eq('G20-G22')
  end

  it 'doubles the Ogdensburg and Boston bonus for the owner of the Ogdensburg RR' do
    train = buy_train!(corporation, '2')
    expect(route_through(train, 'A6', 'G22').revenue).to eq(40 + 120)

    ogdensburg.owner = corporation
    expect(route_through(train, 'A6', 'G22').revenue).to eq(40 + 240)
  end

  it 'only doubles bonuses that include Ogdensburg' do
    ogdensburg.owner = corporation
    route = route_through(buy_train!(corporation, '2'), 'B3', 'G22')

    expect(route.revenue).to eq(60 + 150)
  end

  it 'pays no bonus for a location that the train skips off the end of its route' do
    advance_phase!('II')
    route = route_through(buy_train!(corporation, '3/5'), 'A20', 'G22', 'G20', 'G18', 'H17')

    counting_albany = route.visited_stops - [stop('G20'), stop('G18')]
    skipping_albany = route.visited_stops - [stop('A20'), stop('G18')]

    expect(game.revenue_for(route, counting_albany)).to eq(40 + 30 + 20 + 100)
    expect(game.revenue_for(route, skipping_albany)).to eq(30 + 10 + 20)
  end

  it 'shows no bonus on a route without a token' do
    route = route_through(buy_train!(game.corporations.last, '2+1'), 'A20', 'G22')

    expect(route.revenue_str).to eq('G22-A20')
  end

  it 'stops doubling the Ogdensburg bonus after Phase III' do
    ogdensburg.owner = corporation
    advance_phase!('IV')
    route = route_through(buy_train!(corporation, '6/9'), 'A6', 'G22')

    expect(route.revenue).to eq(40 + 180)
  end
end
