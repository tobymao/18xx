# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::G1822::Game do
    let(:game) { described_class.new(%w[a b c], seed: 1) }
    let(:corporation) { game.corporation_by_id('NER') }
    let(:train) { game.depot.trains.find { |t| t.name == '3' } }

    before do
      train.owner = corporation
      corporation.trains << train
      city = game.hex_by_id('F33').tile.cities.first
      city.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    end

    it 'does not allow a route from Pontypool through Merthyr Tydfil to Cardiff' do
      route = Route.new(game, game.phase, train, connection_hexes: [%w[F35 E34], %w[E34 E32 F33]])

      expect { route.revenue }.to raise_error(GameError, 'Route cannot continue beyond Merthyr Tydfil or Pontypool')
    end

    it 'allows a direct route between Pontypool and Merthyr Tydfil' do
      route = Route.new(game, game.phase, train, connection_hexes: [%w[F33 E34]])

      expect { route.revenue }.not_to raise_error
    end

    it 'allows a route from Cardiff through Merthyr Tydfil to Pontypool' do
      city = game.hex_by_id('F35').tile.cities.first
      city.place_token(corporation, corporation.tokens[1], free: true, check_tokenable: false)
      route = Route.new(game, game.phase, train, connection_hexes: [%w[F35 E34], %w[E34 E32 F33]])

      expect { route.revenue }.not_to raise_error
    end
  end
end
