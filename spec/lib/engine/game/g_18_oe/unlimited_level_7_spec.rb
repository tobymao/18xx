# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE unlimited level 7 trains' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:major) { start_major!(game, 'LNWR', player) }
  let(:round) do
    major
    game.fulfill_train_obligation!(major)
    operate_as!(enter_round!(game, game.operating_round(2)), major)
  end
  let(:step) { round_step(round, Engine::Game::G18OE::Step::BuyTrain) }

  def level_7s
    game.depot.upcoming.select { |train| train.sym == '7+7' }
  end

  def unlimited_level_7
    level_7s.find(&:unlimited)
  end

  def base_level_7s
    level_7s.reject(&:unlimited)
  end

  def reach_level_7_phase!
    game.depot.upcoming.take_while { |train| train.sym != '7+7' }.each { |train| game.depot.remove_train(train) }
    game.phase.next! until game.phase.name == '7'
  end

  it 'adds an unlimited 7+7 without a 4D side after the level 8 trains' do
    level_8s = game.depot.upcoming.select { |train| train.sym == '8+8' }

    expect(base_level_7s.size).to eq(14)
    expect(base_level_7s).to all(satisfy { |train| train.variants.keys == %w[7+7 4D] })
    expect(unlimited_level_7.variants.keys).to eq(['7+7'])
    expect(unlimited_level_7.price).to eq(750)
    expect(game.depot.upcoming.index(unlimited_level_7)).to be > game.depot.upcoming.index(level_8s.last)
    expect(game.depot.trains.map(&:id).uniq.size).to eq(game.depot.trains.size)
  end

  it 'keeps the base level 7 count in the extended full game' do
    game = new_game(optional_rules: [:extended_full_game])
    level_7s = game.depot.upcoming.select { |train| train.sym == '7+7' }

    expect(level_7s.count(&:unlimited)).to eq(1)
    expect(level_7s.count { |train| !train.unlimited }).to eq(17)
  end

  it 'keeps the base level 7 count in a scenario' do
    game = new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game)
    level_7s = game.depot.upcoming.select { |train| train.sym == '7+7' }

    expect(level_7s.count(&:unlimited)).to eq(1)
    expect(level_7s.count { |train| !train.unlimited }).to eq(4)
    expect(level_7s.find(&:unlimited).events).to be_empty
  end

  it 'becomes buyable together with the level 8 trains' do
    reach_level_7_phase!
    base_level_7s.each { |train| game.depot.remove_train(train) }
    fund!(game, major)

    expect(step.buyable_trains(major).map(&:sym)).not_to include('7+7', '8+8')

    game.event_level_8_available!

    expect(step.buyable_trains(major)).to include(unlimited_level_7)
    expect(step.buyable_trains(major).map(&:sym)).to include('8+8')
  end

  it 'is offered only after the base level 7s are gone' do
    reach_level_7_phase!
    game.event_level_8_available!

    expect(step.buyable_trains(major)).not_to include(unlimited_level_7)
    expect(step.buyable_trains(major)).to include(base_level_7s.first)
  end

  it 'is the cheapest train a trainless major must buy once the base level 7s are gone' do
    reach_level_7_phase!
    base_level_7s.each { |train| game.depot.remove_train(train) }
    game.event_level_8_available!

    expect(step.must_buy_train?(major)).to be(true)
    expect(game.depot.min_depot_train(major)).to eq(unlimited_level_7)
  end

  it 'leaves another unlimited 7+7 in the Locomotive Works when one is bought' do
    reach_level_7_phase!
    base_level_7s.each { |train| game.depot.remove_train(train) }
    game.event_level_8_available!
    bought = unlimited_level_7
    fund!(game, major, 750)

    step.process_buy_train(Engine::Action::BuyTrain.new(major, train: bought, price: 750))

    expect(major.trains).to eq([bought])
    expect(unlimited_level_7).not_to eq(bought)
    expect(unlimited_level_7.variants.keys).to eq(['7+7'])
    expect(game.train_by_id(unlimited_level_7.id)).to eq(unlimited_level_7)
  end
end
