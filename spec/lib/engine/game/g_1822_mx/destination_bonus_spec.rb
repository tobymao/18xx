# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::G1822MX::Game do
    let(:game) { described_class.new(%w[a b c], seed: 1) }
    let(:corporation) { game.corporation_by_id('CHP') }
    let(:half_pay_train) { game.depot.trains.find { |train| train.name == '3/2P' } }
    let(:full_pay_train) { game.depot.trains.find { |train| train.name == 'L' }.tap { |train| train.variant = '2' } }

    def lay_tile(hex_id, name, exits)
      tile = game.tiles.find { |t| t.name == name && !t.hex }
      rotation = (0..5).find { |r| tile.rotate!(r).exits.sort == exits }
      tile.rotate!(rotation)
      game.tiles.delete(tile)
      game.hex_by_id(hex_id).lay(tile)
    end

    def lay_two_tracks_from_home_to_destination
      lay_tile('F15', '5', [0, 5])
      lay_tile('H11', '5', [3, 4])
      lay_tile('G14', '8', [1, 3])
      lay_tile('G12', '8', [0, 4])
      lay_tile('G16', '58', [0, 2])
      lay_tile('H15', '8', [1, 3])
      lay_tile('H13', '9', [1, 4])
    end

    before do
      lay_two_tracks_from_home_to_destination

      home = game.hex_by_id('F15').tile.cities.first
      home.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
      token = Token.new(corporation, type: :destination)
      corporation.tokens << token
      game.place_destination_token(corporation, game.hex_by_id('H11'), token, log: false)

      [half_pay_train, full_pay_train].each do |train|
        train.owner = corporation
        corporation.trains << train
      end
    end

    def total_revenue(trains)
      routes = []
      trains.each do |train|
        connections = train == half_pay_train ? [%w[F15 G16], %w[G16 H15 H13 H11]] : [%w[F15 G14 G12 H11]]
        routes << Route.new(game, game.phase, train, routes: routes, connection_hexes: connections)
      end
      game.routes_revenue(routes)
    end

    it 'gives a tied destination bonus to a full-pay train, whichever route was entered first' do
      expect(total_revenue([half_pay_train, full_pay_train])).to eq(90)
      expect(total_revenue([full_pay_train, half_pay_train])).to eq(90)
    end

    it 'treats a half-pay train with a Pullman attached the same way' do
      half_pay_train.name += '+'

      expect(total_revenue([full_pay_train, half_pay_train])).to eq(90)
    end

    it 'gives the destination bonus to the half-pay train when it is the only one that earns it' do
      expect(total_revenue([half_pay_train])).to eq(40)
    end
  end
end
