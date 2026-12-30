# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18India::Game do
  let(:players) { %w[a b] }

  subject(:game) { Engine::Game::G18India::Game.new(players) }

  def make_stop(location_name)
    tile = double('tile', location_name: location_name)
    double('stop', tile: tile)
  end

  describe '#variable_value_city_revenue' do
    let(:kolkata) { double('stop', tile: double('tile', location_name: 'KOLKATA', color: :green), revenue_to_render: 40) }
    let(:haldia) { game.hex_by_id('P19').tile.towns.first }
    let(:dhaka) { game.hex_by_id('R17').tile.cities.first }
    let(:china) { game.hex_by_id('Q10').tile.cities.first }
    let(:nepal) { game.hex_by_id('M10').tile.cities.first }

    def variable_value_city_total(visited_stops, stops: visited_stops, multiplier: nil)
      train = double('train', multiplier: multiplier, distance: 4, name: '4')
      route = double('route', visited_stops: visited_stops, train: train, phase: game.phase)
      variable_stops = stops.select { |stop| stop.tile.color == :red }
      variable_stops.sum { |stop| stop.route_revenue(game.phase, train) } + game.variable_value_city_revenue(route, stops)
    end

    it 'adds the highest-valued Non-Variable City on the route to each printed bonus' do
      expect(variable_value_city_total([kolkata, haldia, dhaka, china])).to eq(50 + 60)
    end

    it 'uses a base of 20 when the route only has Variable Value Cities' do
      expect(variable_value_city_total([china, nepal])).to eq(40 + 30)
    end

    it 'uses a base of 20 when every other stop is worth less' do
      expect(variable_value_city_total([china, haldia])).to eq(40)
    end

    it 'uses the highest-valued Non-Variable City even when the train does not count it' do
      expect(variable_value_city_total([kolkata, dhaka, china], stops: [dhaka, china])).to eq(50 + 60)
    end

    it 'multiplies the whole value for a train that multiplies revenue' do
      expect(variable_value_city_total([kolkata, china], multiplier: 2)).to eq(120)
    end
  end

  describe '#connection_bonus' do
    # connection_bonus uses the `stops` parameter (paid stops), not visited_stops.
    # A 4E train visits unlimited cities but only pays for 4. This test verifies
    # that the bonus only fires when both pair cities are among the paid stops.

    it 'returns 100 when both Delhi and Kochi are paid stops' do
      stops = [make_stop('DELHI'), make_stop('KOCHI'), make_stop('ALLAHABAD')]
      expect(game.connection_bonus(nil, stops)).to eq(100)
    end

    it 'returns 0 when only one city of the Delhi/Kochi pair is a paid stop' do
      stops = [make_stop('DELHI'), make_stop('ALLAHABAD')]
      expect(game.connection_bonus(nil, stops)).to eq(0)
    end

    it 'returns 80 when both Karachi and Chennai are paid stops' do
      stops = [make_stop('KARACHI'), make_stop('CHENNAI')]
      expect(game.connection_bonus(nil, stops)).to eq(80)
    end

    it 'returns 80 when both Lahore and Kolkata are paid stops' do
      stops = [make_stop('LAHORE'), make_stop('KOLKATA')]
      expect(game.connection_bonus(nil, stops)).to eq(80)
    end

    it 'returns 70 when both Nepal and Mumbai are paid stops' do
      stops = [make_stop('NEPAL'), make_stop('MUMBAI')]
      expect(game.connection_bonus(nil, stops)).to eq(70)
    end

    it 'accumulates multiple bonuses when multiple pairs are all paid stops' do
      stops = [make_stop('DELHI'), make_stop('KOCHI'), make_stop('NEPAL'), make_stop('MUMBAI')]
      expect(game.connection_bonus(nil, stops)).to eq(170)
    end
  end
end
