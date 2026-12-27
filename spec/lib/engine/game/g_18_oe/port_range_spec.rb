# frozen_string_literal: true

require 'spec_helper'
require 'json'
require_relative 'helpers'
require_relative 'route_helpers'

describe 'G18OE port range highlight (§11.3.4, §11.3.5)' do
  include G18OESpecHelpers

  let(:fixture) { JSON.parse(File.read('public/fixtures/18OE/full_game_7p.json')) }

  def hex_lit?(step, entity, game, hex_id)
    step.available_hex(entity, game.hex_by_id(hex_id))
  end

  it 'lights GWR land routes and its own port but dims far ports at action 948' do
    game = Engine::Game.load(fixture, at_action: 948, strict: true)
    gwr = game.corporation_by_id('GWR')
    step = game.round.active_step

    %w[K26 L25 M26 N29 L21].each do |hex_id|
      expect(hex_lit?(step, gwr, game, hex_id)).to be(true), "#{hex_id} should be lit"
    end
    %w[AA26 AC4 AD3 AB73 AH85 E20 M32 O2 T21].each do |hex_id|
      expect(hex_lit?(step, gwr, game, hex_id)).to be(false), "#{hex_id} should be dimmed"
    end
  end

  it 'lights RCP ports used by its legal crossing and dims ports out of range at action 971' do
    game = Engine::Game.load(fixture, at_action: 971, strict: true)
    rcp = game.corporation_by_id('RCP')
    step = game.round.active_step

    %w[AC6 Z1 Z3 AC4 X1].each do |hex_id|
      expect(hex_lit?(step, rcp, game, hex_id)).to be(true), "#{hex_id} should be lit"
    end
    %w[AA26 AH85 AB73 O2 T21 E20 M28].each do |hex_id|
      expect(hex_lit?(step, rcp, game, hex_id)).to be(false), "#{hex_id} should be dimmed"
    end
  end

  it 'lets the largest train limit decide each place' do
    game = Engine::Game.load(fixture, at_action: 948, strict: true)
    gwr = game.corporation_by_id('GWR')
    step = game.round.active_step

    expect(hex_lit?(step, gwr, game, 'E20')).to be(false)
    expect(hex_lit?(step, gwr, game, 'F25')).to be(false)

    train = game.trains.find { |t| t.name == '4' && !t.owner.is_a?(Engine::Corporation) }
    game.buy_train(gwr, train, :free)

    expect(hex_lit?(step, gwr, game, 'E20')).to be(true)
    expect(hex_lit?(step, gwr, game, 'F25')).to be(true)
  end

  it 'counts a port authority saving in the range' do
    game = Engine::Game::G18OE::Game.new(%w[a b c], seed: 1)
    dsj = game.corporation_by_id('DSJ')
    city = game.hex_by_id('I50').tile.cities.first
    city.place_token(dsj, Engine::Token.new(dsj), free: true, check_tokenable: false)
    game.clear_graph
    train = game.trains.find { |t| t.name == '2+2' && !t.owner.is_a?(Engine::Corporation) }
    game.buy_train(dsj, train, :free)
    step = Engine::Game::G18OE::Step::Route.new(game, [])

    expect(step.available_hex(dsj, game.hex_by_id('E20'))).to be(false)

    game.instance_variable_get(:@port_authorities)[dsj] << :north_sea
    game.clear_graph

    expect(step.available_hex(dsj, game.hex_by_id('E20'))).to be(true)
  end

  describe 'on the Baltic map' do
    include_context 'with 18OE route helpers'

    let(:corp) { game.corporation_by_id('DSJ') }

    before { baltic! }

    it 'keeps every hex of a legal ferry route lit' do
      token!('I50', corp)
      token!('I52', corp)
      train = buy_train!('4')
      routes = Engine::AutoRouter.new(game).path([train], corp).first[train]
      route = routes.find do |candidate|
        candidate.visited_stops.map { |stop| stop.hex.id }.include?('K60')
      end
      expect(route).not_to be_nil
      step = Engine::Game::G18OE::Step::Route.new(game, [])

      (route.paths.map(&:hex) + route.hexes).uniq.each do |hex|
        expect(step.available_hex(corp, hex)).to be(true), "#{hex.id} should be lit"
      end
    end
  end
end
