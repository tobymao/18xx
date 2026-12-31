# frozen_string_literal: true

require_relative 'helpers'

describe 'G1833NE route locations' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporations.first }
  let(:train) { buy_train!(corporation, '3/5') }
  let(:montreal_loop) { [%w[B3 C4], %w[C4 C2], %w[C2 B3]] }

  def route_between_cities_on(hex_id)
    token!(hex_id, corporation)
    route = route_through(train, hex_id)
    route.touch_node(hex(hex_id).tile.cities.last)
    route
  end

  it 'does not let a route visit both cities on the printed Montreal tile' do
    lay_track!(montreal_loop, 'B3' => :printed)

    expect { route_between_cities_on('B3').revenue }.to raise_error(Engine::GameError, /group Montreal/)
  end

  it 'does not let a route visit both cities on the green Montreal tile' do
    lay_track!(montreal_loop, 'B3' => :printed)
    hex('B3').lay(game.tiles.find { |tile| tile.name == 'N25' })

    expect { route_between_cities_on('B3').revenue }.to raise_error(Engine::GameError, /group Montreal/)
  end

  it 'does not let a route visit both New Bedford and Plymouth' do
    lay_track!([%w[H25 H23], %w[H23 G24], %w[G24 G26], %w[G26 H25]], 'H25' => :printed)

    expect { route_between_cities_on('H25').revenue }.to raise_error(Engine::GameError, /group NewBedfordPlymouth/)
  end

  it 'does not let a route visit both Albany and Troy' do
    lay_track!(
      %w[A20 B21 C20 D21 D19 C18 B17].each_cons(2).to_a,
      'A20' => :printed, 'B17' => :printed, 'D21' => 'city=revenue:20'
    )
    token!('D21', corporation)

    expect { route_through(train, 'A20', 'D21', 'B17').revenue }.to raise_error(Engine::GameError, /group AlbanyTroy/)
  end
end
