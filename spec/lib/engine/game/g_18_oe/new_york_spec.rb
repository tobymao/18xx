# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'
require_relative 'route_helpers'

describe 'G18OE New York before the first level 3 train (BGG 1170655, §11.3.1)' do
  include G18OESpecHelpers

  include_context 'with 18OE route helpers'

  let(:corp) { game.corporation_by_id('RCP') }
  let(:two_plus_two) { buy_train!('2+2') }

  before do
    token!('Z1', corp)
    fund!(game, corp, 125)
    game.buy_port_authority!(corp, :north_sea)
  end

  def new_york_route(train = two_plus_two)
    explicit_route(train, city('Z1'), offboard('N1'))
  end

  def buy_first_level_3!
    player = game.players.first
    minor = start_minor!(game, 'K', player, 'RU')
    round = operate_as!(enter_round!(game, game.operating_round(1)), minor)
    step = round_step(round, Engine::Game::G18OE::Step::BuyTrain)
    allow(game).to receive(:major_phase?).and_return(true)
    game.fulfill_train_obligation!(minor)
    game.instance_variable_set(:@first_or_complete, true)
    game.depot.upcoming.select { |t| t.name == '2+2' }.each { |t| game.depot.remove_train(t) }
    fund!(game, minor, 300)
    train = game.depot.upcoming.find { |t| t.name == '3' }
    step.process_buy_train(Engine::Action::BuyTrain.new(minor, train: train, price: 200))
  end

  it 'rejects a route to New York in Train Phase 2' do
    expect(game.phase.name).to eq('2')
    expect { new_york_route.revenue }.to raise_error(Engine::GameError, /New York has no value/)
  end

  it 'allows a route to New York after the first level 3 train is bought' do
    buy_first_level_3!

    expect(game.phase.name).to eq('3')
    expect(new_york_route.revenue).to eq(110)
  end
end
