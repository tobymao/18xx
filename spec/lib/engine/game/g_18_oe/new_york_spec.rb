# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'
require_relative 'route_helpers'

describe 'G18OE New York before the first level 3 train (BGG 1170655, §11.3.1)' do
  include G18OESpecHelpers

  include_context 'with 18OE route helpers'

  let(:corp) { game.corporation_by_id('RCP') }

  before do
    token!('Z1', corp)
    fund!(game, corp, 125)
    game.buy_port_authority!(corp, :north_sea)
  end

  def new_york_route
    explicit_route(buy_train!('2+2'), city('Z1'), offboard('N1'))
  end

  it 'rejects a route to New York in Train Phase 2' do
    expect { new_york_route.revenue }.to raise_error(Engine::GameError, /New York is not a valid stop in this phase/)
  end

  it 'allows a route to New York in Train Phase 3' do
    game.phase.next!

    expect(new_york_route.revenue).to eq(110)
  end
end
