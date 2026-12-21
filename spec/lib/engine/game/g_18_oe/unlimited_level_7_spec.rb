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

  def level_7s(game = self.game)
    game.depot.upcoming.select { |train| train.sym == '7+7' }
  end

  def unlimited_level_7
    level_7s.find(&:unlimited)
  end

  def event_positions(game)
    level_7s(game).each_index.select do |index|
      level_7s(game)[index].events.any? { |event| event['type'] == 'unlimited_level_7s_available' }
    end
  end

  def buy_level_7s!(variant: '7+7')
    game.depot.upcoming.take_while { |train| train.sym != '7+7' }.each { |train| game.depot.remove_train(train) }
    game.phase.next! until game.phase.name == '7'
    level_7s.each do |train|
      train.variant = variant
      game.buy_train(major, train, :free)
      game.phase.buying_train!(major, train, game.depot)
    end
  end

  def empty_trains!(corporation)
    corporation.trains.dup.each { |train| game.depot.reclaim_train(train) }
    game.depot.discarded.clear
  end

  it 'puts the unlimited 7+7 event on the last level 7 card' do
    expect(event_positions(game)).to eq([13])
    expect(event_positions(new_game(optional_rules: [:extended_full_game]))).to eq([16])
    expect(event_positions(new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game))).to eq([3])
  end

  it 'adds no unlimited 7+7 before the last level 7 is bought' do
    expect(game.depot.trains.none?(&:unlimited)).to be(true)
  end

  it 'adds an unlimited 7+7 without a 4D side when the last level 7 is bought' do
    buy_level_7s!(variant: '4D')

    expect(unlimited_level_7.variants.keys).to eq(['7+7'])
    expect(unlimited_level_7.price).to eq(750)
    expect(unlimited_level_7.level).to eq(7)
    expect(game.depot.depot_trains).to include(unlimited_level_7)
    expect(game.train_by_id(unlimited_level_7.id)).to eq(unlimited_level_7)
  end

  it 'is the cheapest train a trainless major must buy' do
    buy_level_7s!
    empty_trains!(major)

    expect(step.must_buy_train?(major)).to be(true)
    expect(game.depot.min_depot_train(major)).to eq(unlimited_level_7)
  end

  it 'leaves another unlimited 7+7 in the Locomotive Works when one is bought' do
    buy_level_7s!
    empty_trains!(major)
    bought = unlimited_level_7
    fund!(game, major, 750)

    step.process_buy_train(Engine::Action::BuyTrain.new(major, train: bought, price: 750))

    expect(major.trains).to eq([bought])
    expect(unlimited_level_7).not_to eq(bought)
    expect(unlimited_level_7.variants.keys).to eq(['7+7'])
    expect(game.train_by_id(unlimited_level_7.id)).to eq(unlimited_level_7)
  end
end
