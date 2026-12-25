# frozen_string_literal: true

require_relative 'helpers'

describe 'G1833NE Delaware & Hudson RR' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporations.first }

  before do
    lay_track!(
      [%w[A12 G22], %w[G22 I14], %w[I14 B3]],
      'A12' => 'offboard=revenue:70', 'G22' => 'city=revenue:50', 'I14' => 'city=revenue:40', 'B3' => 'city=revenue:50'
    )
    token!('G22', corporation)
    game.company_by_id('P6').owner = corporation
    advance_phase!('III')
  end

  it 'counts A12 when the train runs to Montreal' do
    route = route_through(buy_train!(corporation, '4/7'), 'A12', 'G22', 'I14', 'B3')

    expect(route.revenue).to eq(70 + 50 + 40 + 50 + 200 + 120)
  end

  it 'does not count A12 when the train skips Montreal off the end of its route' do
    route = route_through(buy_train!(corporation, '4/7'), 'A12', 'G22', 'I14', 'B3')

    expect(game.revenue_for(route, [stop('A12'), stop('G22'), stop('I14')])).to eq(50 + 40)
  end

  it 'does not count A12 when only an extension reaches Montreal' do
    route = route_through(buy_train!(corporation, '3+3'), 'A12', 'G22', 'I14', 'B3')

    expect(route.revenue).to eq(50 + 40 + 50)
  end
end
