# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE buy trains (§11.6)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:minor) { start_minor!(game, 'K', player, 'RU') }
  let(:round) do
    minor
    operate_as!(enter_round!(game, game.operating_round(1)), minor)
  end
  let(:step) { round_step(round, Engine::Game::G18OE::Step::BuyTrain) }

  def card(name)
    game.depot.upcoming.find { |t| t.name == name }
  end

  def after_first_or!
    game.instance_variable_set(:@first_or_complete, true)
    game.depot.upcoming.select { |t| t.name == '2+2' }.each { |t| game.depot.remove_train(t) }
  end

  def buy!(entity, train, price, variant: nil)
    step.process_buy_train(Engine::Action::BuyTrain.new(entity, train: train, price: price, variant: variant))
  end

  it 'makes a railroad buy its reserved 2+2 in its first OR (§11.6.1)' do
    expect(step.must_buy_train?(minor)).to be(true)
    expect(step.buyable_trains(minor).map(&:name).uniq).to eq(['2+2'])
  end

  it 'records that the reserved 2+2 was bought (§11.6.1)' do
    buy!(minor, card('2+2'), 100)

    expect(game.fulfilled_train_obligation?(minor)).to be(true)
  end

  context 'when a regional converts to a major' do
    let(:regional) { start_regional!(game, 'LNWR', player) }
    let(:conversion_step) { Engine::Game::G18OE::Step::BuySellParShares.new(game, []) }
    let(:round) do
      regional
      operate_as!(enter_round!(game, game.operating_round(1)), regional)
    end

    it 'requires the reserved 2+2 after conversion before the first OR (§11.6.1)' do
      conversion_step.float_major(regional)

      expect(regional.type).to eq(:major)
      expect(game.fulfilled_train_obligation?(regional)).to be(false)
      expect(step.must_buy_train?(regional)).to be(true)
      expect(step.buyable_trains(regional).map(&:name).uniq).to eq(['2+2'])
      expect(step.buyable_trains(regional)).to all(be_from_depot)

      fund!(game, regional, 100)
      buy!(regional, card('2+2'), 100)

      expect(game.fulfilled_train_obligation?(regional)).to be(true)
      expect(step.must_buy_train?(regional)).to be(false)
      expect(step.buyable_trains(regional)).to be_empty
    end

    it "preserves a regional's fulfilled obligation on conversion (§11.6.1)" do
      fund!(game, regional, 100)
      train = card('2+2')
      buy!(regional, train, 100)
      conversion_step.float_major(regional)

      expect(regional.type).to eq(:major)
      expect(game.fulfilled_train_obligation?(regional)).to be(true)
      expect(regional.trains).to eq([train])
      expect(step.must_buy_train?(regional)).to be(false)
      expect(step.buyable_trains(regional)).to be_empty
    end
  end

  it 'sells no level 3 before the Major RR Phase (§8.2)' do
    game.fulfill_train_obligation!(minor)
    after_first_or!

    expect(step.buyable_trains(minor)).to eq([])
  end

  it 'sells no level 3 in the first OR of the game (§11.6)' do
    allow(game).to receive(:major_phase?).and_return(true)
    game.fulfill_train_obligation!(minor)

    expect(step.buyable_trains(minor)).to eq([])
  end

  it 'sells level 3 trains after the first OR once the Major RR Phase began (§8.3)' do
    allow(game).to receive(:major_phase?).and_return(true)
    game.fulfill_train_obligation!(minor)
    after_first_or!
    names = step.buyable_trains(minor).map(&:name)

    expect(names).to include('3')
    expect(names).not_to include('2+2')
  end

  it 'unlocks level 3 trains when the first OR ends' do
    allow(game).to receive(:major_phase?).and_return(true)
    round
    game.instance_variable_set(:@operating_rounds, 2)
    game.next_round!

    expect(game.non_starter_trains_available?).to be(true)
  end

  it 'makes level 3 buyable when the first OR ends without clearing the depot cache' do
    allow(game).to receive(:major_phase?).and_return(true)
    game.fulfill_train_obligation!(minor)
    expect(step.buyable_trains(minor)).to eq([])

    game.instance_variable_set(:@first_or_complete, true)

    expect(step.buyable_trains(minor).map(&:name)).to include('3')
  end

  it 'starts phase 3 with the first level 3 train (§5.2)' do
    allow(game).to receive(:major_phase?).and_return(true)
    game.fulfill_train_obligation!(minor)
    after_first_or!
    fund!(game, minor, 300)
    cash = minor.cash
    buy!(minor, card('3'), 200)

    expect(game.phase.name).to eq('3')
    expect(cash - minor.cash).to eq(200)
  end

  context 'when a reserved 2+2 is still in the depot after the first OR' do
    def keep_one_reserved_2_2!
      allow(game).to receive(:major_phase?).and_return(true)
      game.fulfill_train_obligation!(minor)
      game.instance_variable_set(:@first_or_complete, true)
      game.depot.upcoming.select { |t| t.name == '2+2' }.drop(1).each { |t| game.depot.remove_train(t) }
      game.depot.depot_trains(clear: true)
    end

    it 'sells level 3 trains beside it (§8.3, §11.6)' do
      keep_one_reserved_2_2!
      names = step.buyable_trains(minor).map(&:name)

      expect(names).to include('3')
      expect(names).not_to include('2+2')
    end

    it 'keeps the 2+2 for a railroad that still owes it (§11.6.1)' do
      keep_one_reserved_2_2!
      owing = start_regional!(game, 'LNWR', game.players.last)
      operate_as!(round, owing)

      expect(step.buyable_trains(owing).map(&:name).uniq).to eq(['2+2'])
    end

    it 'starts phase 3 with the first level 3 train bought beside it (§5.2)' do
      keep_one_reserved_2_2!
      fund!(game, minor, 300)
      buy!(minor, card('3'), 200)

      expect(game.phase.name).to eq('3')
    end

    it 'sells level 4 trains once every level 3 train is gone (§8.3)' do
      keep_one_reserved_2_2!
      fund!(game, minor, 2000)
      buy!(minor, card('3'), 200)
      game.depot.upcoming.select { |t| t.name == '3' }.each { |t| game.depot.remove_train(t) }
      game.depot.depot_trains(clear: true)

      expect(step.buyable_trains(minor).map(&:name)).to include('4')
    end
  end

  context 'when a 2+2 is owned by another railroad or in the Open Market' do
    let(:major) { start_major!(game, 'LNWR', player) }
    let(:regional) { start_regional!(game, 'GWR', player) }
    let(:round) do
      regional
      operate_as!(enter_round!(game, game.operating_round(1)), major)
    end

    before do
      allow(game).to receive(:major_phase?).and_return(true)
      game.instance_variable_set(:@first_or_complete, true)
      game.fulfill_train_obligation!(major)
      game.fulfill_train_obligation!(regional)
    end

    def regional_2_2!
      train = card('2+2')
      game.buy_train(regional, train, :free)
      train
    end

    def open_market_2_2!
      train = regional_2_2!
      game.depot.reclaim_train(train)
      train
    end

    it 'lets a major buy a 2+2 from another railroad (§11.6)' do
      train = regional_2_2!
      fund!(game, major, 500)

      expect(step.buyable_trains(major)).to include(train)
    end

    it 'offers an Open Market 2+2 (§11.6.3)' do
      train = open_market_2_2!
      fund!(game, major, 500)

      expect(step.buyable_trains(major)).to include(train)
    end

    it 'force buys an Open Market 2+2 as the cheapest un-rusted train (§11.6.4)' do
      train = open_market_2_2!

      expect(game.depot.min_depot_train(major)).to eq(train)
      expect(step.buyable_trains(major)).to include(train)
    end

    it 'still withholds the reserved 2+2 in the Locomotive Works (§11.6.1)' do
      fund!(game, major, 500)

      expect(step.buyable_trains(major).map(&:name)).not_to include('2+2')
      expect(game.depot.min_depot_train(major).name).to eq('3')
    end
  end

  it 'offers the next level in the depot before it may be bought (§11.6)' do
    expect(game.depot.depot_trains.map(&:name)).to include('2+2', '3')
    expect(step.buyable_trains(minor).map(&:name).uniq).to eq(['2+2'])
  end

  it 'sells the 3+3 side for £225 (§11.6.4)' do
    allow(game).to receive(:major_phase?).and_return(true)
    game.fulfill_train_obligation!(minor)
    after_first_or!
    fund!(game, minor, 300)
    buy!(minor, card('3'), 225, variant: '3+3')

    expect(minor.trains.map(&:name)).to eq(['3+3'])
  end

  it "rounds Minor J's 10% train discount up in the railroad's favour" do
    j = start_minor!(game, 'J', player, 'IT')
    ability = j.abilities.find { |a| a.type == :train_discount }

    expect(ability.discounted_price(card('3'), 225)).to eq(202)
  end

  it "prices Minor J's cheapest train with its discount applied once" do
    j = start_minor!(game, 'J', player, 'IT')
    operate_as!(round, j)

    expect(step.cheapest_train_price(j)).to eq(90)
  end

  it 'allows buying from other railroads only in the Major RR Phase (§8.2, §8.3)' do
    expect(game.can_buy_train_from_others?).to be(false)

    allow(game).to receive(:major_phase?).and_return(true)
    expect(game.can_buy_train_from_others?).to be(true)
  end

  it 'makes a major without trains buy one (§11.6)' do
    major = start_major!(game, 'LNWR', player)
    game.fulfill_train_obligation!(major)
    round = enter_round!(game, game.operating_round(1))

    expect(round_step(round, Engine::Game::G18OE::Step::BuyTrain).must_buy_train?(major)).to be(true)
  end

  it 'rusts every 2+2 when the first level 4 is bought (§5.2)' do
    game.buy_train(minor, card('2+2'), :free)
    game.rust_trains!(card('4'), minor)

    expect(minor.trains).to be_empty
  end

  it 'ends the reserved train obligation in phase 4 (§11.6.1)' do
    2.times { game.phase.next! }

    expect(game.train_obligation_active?).to be(false)
  end

  it 'puts the level 8 card under the fourth level 7 train (§11.6)' do
    level_7s = game.depot.upcoming.select { |t| t.name == '7+7' }
    expected = Array.new(level_7s.size) { |i| i == 3 ? ['level_8_available'] : [] }

    expect(level_7s.map { |t| t.events.map { |e| e['type'] } & ['level_8_available'] }).to eq(expected)
  end

  it 'makes level 8 trains buyable once the event fires' do
    expect(game.level8_train_available?).to be(false)

    game.event_level_8_available!

    expect(game.level8_train_available?).to be(true)
  end

  it 'limits 4D and 5D trains to 4 and 5 cities (§11.3.3)' do
    city_limits = { '7+7' => '4D', '8+8' => '5D' }.to_h do |name, side|
      [side, card(name).variants[side][:distance].find { |d| d['nodes'].include?('city') }['visit']]
    end

    expect(city_limits).to eq('4D' => 4, '5D' => 5)
  end
end
