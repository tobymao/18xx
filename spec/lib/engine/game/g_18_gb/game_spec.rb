# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18GB::Game do
  describe '#max_combination_bonuses' do
    let(:game) { described_class.new(%w[a b c]) }
    let(:compass_hexes) { game.instance_variable_get(:@scenario)['compass-hexes'] }
    let(:north) { (compass_hexes['N'] - compass_hexes['E']).first }
    let(:south) { (compass_hexes['S'] - compass_hexes['E'] - compass_hexes['W']).first }
    let(:trains) { game.trains.first(2) }

    def route(train, *hex_ids)
      paths = hex_ids.map { |id| instance_double(Engine::Part::Path, hex: game.hex_by_id(id)) }
      instance_double(Engine::Route, train: train, phase: game.phase, ordered_paths: paths)
    end

    it 'gives the compass bonus to the side with fewer routes when another train reaches the other side' do
      north_route = route(trains[0], north)
      south_routes = Array.new(2) { route(trains[1], south) }
      both_ends = route(trains[1], north, south)
      bonuses = game.max_combination_bonuses([north_route, *south_routes, both_ends])

      expect(bonuses[north_route]).to eq(game.ns_bonus_offboard.route_revenue(game.phase, trains[0]))
      expect(bonuses.values_at(*south_routes, both_ends)).to eq([0, 0, 0])
    end

    it 'gives nothing when only one train reaches both sides' do
      routes = [route(trains[0], north), route(trains[0], south), route(trains[1], north, south)]

      expect(game.max_combination_bonuses(routes).values_at(*routes)).to eq([0, 0, 0])
    end
  end
end
