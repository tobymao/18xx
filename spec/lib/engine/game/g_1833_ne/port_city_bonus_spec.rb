# frozen_string_literal: true

require_relative 'helpers'

describe 'G1833NE Montreal and New Haven/Norwich bonus' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporations.first }
  let(:train) { buy_train!(corporation, '3+3') }

  before do
    lay_track!(
      [%w[B3 E26], %w[E26 F25], %w[F25 G22]],
      'B3' => 'city=revenue:50', 'E26' => 'city=revenue:20', 'F25' => 'city=revenue:20', 'G22' => 'city=revenue:50'
    )
    token!('B3', corporation)
    advance_phase!('III')
  end

  it 'is paid when the route ends in Norwich' do
    expect(route_through(train, 'B3', 'E26').revenue).to eq(50 + 20 + 50)
  end

  it 'is paid once when the route runs from New Haven to Norwich' do
    route = route_through(train, 'B3', 'E26')
    run = [stop('C26'), stop('B3'), stop('E26')]

    expect(game.direct_connection_bonuses(route, run)).to eq([['Montreal and New Haven/Norwich direct bonus', 50]])
  end

  it 'is not paid when the route passes through Norwich' do
    expect(route_through(train, 'B3', 'E26', 'F25').revenue).to eq(50 + 20 + 20)
  end

  it 'is paid when the main run ends in Norwich and an extension goes on to Boston' do
    expect(route_through(train, 'B3', 'E26', 'F25', 'G22').revenue).to eq(50 + 20 + 50 + 90)
  end
end
