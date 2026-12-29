# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe 'tied route bonuses in the 1822 family' do
    [
      [Game::G1822::Game, :destination_bonus, :calculate_destination_bonus],
      [Game::G1822CA::Game, :sawmill_bonus, :calculate_sawmill_bonus],
      [Game::G1822PNW::Game, :mill_bonus, :calculate_mill_bonus],
      [Game::G1822PNW::Game, :lumber_baron_bonus, :calculate_lumber_baron_bonus],
    ].each do |game_class, lookup, calculation|
      it "#{game_class.meta.title} gives the #{lookup} to the last of the routes tied for the highest" do
        game = game_class.new(%w[a b c], seed: 1)
        game.sawmill_hex = game.hexes.first if lookup == :sawmill_bonus
        routes = game.depot.trains.first(4).map { |train| Route.new(game, game.phase, train) }
        revenues = routes.zip([20, 40, 40, 20]).to_h
        allow(game).to receive(calculation) { |route| { route: route, revenue: revenues[route] } }

        expect(game.send(lookup, routes)).to eq({ route: routes[2], revenue: 40 })
      end
    end
  end
end
