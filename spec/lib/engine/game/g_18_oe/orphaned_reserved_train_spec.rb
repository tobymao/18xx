# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE orphaned reserved 2+2 trains (§11.6.1, §11.6.4, §9.4)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:other_player) { game.players[1] }
  let(:round) do
    Engine::Round::Operating.new(
      game,
      [Engine::Game::G18OE::Step::BuyTrain, Engine::Game::G18OE::Step::NationalBuyTrains],
      round_num: 2,
    )
  end
  let(:step) { round_step(round, Engine::Game::G18OE::Step::BuyTrain) }

  def card(name)
    game.depot.upcoming.find { |train| train.name == name }
  end

  def prepare_operator!(entity)
    round.entities = [entity]
    round.instance_variable_set(:@current_operator, entity)
    enter_round!(game, round)
    allow(game).to receive(:major_phase?).and_return(true)
    game.instance_variable_set(:@first_or_complete, true)
  end

  it 'moves a national’s unbought reserved 2+2 to the Open Market and lets the next level follow once level 2 is sold out' do
    major = start_major!(game, 'LNWR', player)
    buyer = start_major!(game, 'GWR', other_player)
    game.fulfill_train_obligation!(buyer)
    orphan = card('2+2')
    game.depot.upcoming.select { |train| train.name == '2+2' }.drop(1).each { |train| game.depot.remove_train(train) }
    prepare_operator!(buyer)

    game.form_national!(major)

    expect(major.type).to eq(:national)
    expect(game.depot.upcoming.select { |train| train.name == '2+2' }).to be_empty
    expect(game.depot.discarded).to include(orphan)
    expect(game.reserved_train?(orphan)).to be(false)
    expect(step.buyable_trains(buyer)).to include(orphan)
    expect(game.log.map(&:message)).to include("LNWR's reserved 2+2 goes to the Open Market")

    fund!(game, buyer, 300)
    step.process_buy_train(Engine::Action::BuyTrain.new(buyer, train: orphan, price: 100))

    expect(buyer.trains).to include(orphan)
    expect(game.depot.discarded).not_to include(orphan)
    expect(step.buyable_trains(buyer).map(&:name)).to include('3')

    three = card('3')
    step.process_buy_train(Engine::Action::BuyTrain.new(buyer, train: three, price: 200, variant: '3'))

    expect(game.phase.name).to eq('3')
  end

  it 'releases the reserved 2+2 when its minor is abandoned' do
    minor = start_minor!(game, 'K', player, 'RU')
    orphan = card('2+2')

    game.abandon_minor!(minor)

    expect(game.depot.discarded).to include(orphan)
    expect(game.fulfilled_train_obligation?(minor)).to be(true)
  end

  it 'does not release another card when an abandoned minor already bought its 2+2' do
    minor = start_minor!(game, 'K', player, 'RU')
    game.fulfill_train_obligation!(minor)
    remaining = game.depot.upcoming.select { |train| train.name == '2+2' }

    game.abandon_minor!(minor)

    expect(game.depot.discarded).to be_empty
    expect(game.depot.upcoming.select { |train| train.name == '2+2' }).to eq(remaining)
  end

  it 'releases the reserved 2+2 when its minor merges into a major' do
    major = start_major!(game, 'LNWR', player)
    game.fulfill_train_obligation!(major)
    minor = start_minor!(game, 'K', player, 'UK')
    orphan = card('2+2')

    game.add_minor_charter!(minor, major)

    expect(game.depot.discarded).to include(orphan)
    expect(game.fulfilled_train_obligation?(minor)).to be(true)
  end

  it 'releases its Works 2+2 when an unfulfilled major buys an Open Market 2+2' do
    seller = start_regional!(game, 'GWR', other_player)
    game.fulfill_train_obligation!(seller)
    open_market = card('2+2')
    game.buy_train(seller, open_market, :free)
    game.depot.reclaim_train(open_market)
    buyer = start_major!(game, 'LNWR', player)
    prepare_operator!(buyer)
    fund!(game, buyer, 100)

    step.process_buy_train(Engine::Action::BuyTrain.new(buyer, train: open_market, price: 100))

    expect(buyer.trains).to include(open_market)
    expect(game.fulfilled_train_obligation?(buyer)).to be(true)
    expect(game.depot.discarded.select { |train| train.name == '2+2' }).not_to include(open_market)
    expect(game.depot.discarded.select { |train| train.name == '2+2' }).not_to be_empty
    expect(game.log.map(&:message)).to include("LNWR's reserved 2+2 goes to the Open Market")
  end
end
