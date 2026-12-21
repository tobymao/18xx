# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE unlimited level 7 trains (§11.6.4)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }

  def base_level_7s(depot = game.depot)
    depot.upcoming.select { |train| train.sym == '7+7' && train.variants.key?('4D') }
  end

  def extra_level_7s(depot = game.depot)
    depot.upcoming.select { |train| train.sym == '7+7' && !train.variants.key?('4D') }
  end

  def clear_trains_before_level_7s!(depot = game.depot)
    depot.upcoming.take_while { |train| train.sym != '7+7' }
         .reject { |train| train.name == '2+2' }
         .each { |train| depot.remove_train(train) }
  end

  def remove_base_level_7s!(depot = game.depot)
    base = base_level_7s(depot)
    base.each { |train| depot.remove_train(train) }
    base
  end

  def set_cash!(entity, amount)
    entity.spend(entity.cash, game.bank) if entity.cash.positive?
    game.bank.spend(amount, entity) if amount.positive?
  end

  it 'offers a 7+7-only level 7 train once the base level 7s are gone' do
    clear_trains_before_level_7s!
    base = remove_base_level_7s!

    extra = extra_level_7s.first
    expect(extra).to be_a(Engine::Game::G18OE::Train)
    expect(extra.level).to eq(7)
    expect(extra.variants.keys).to eq(['7+7'])
    expect(extra.price).to eq(750)
    expect(extra.min_price).to eq(750)
    expect(base.map(&:id)).not_to include(extra.id)
    expect(game.depot.depot_trains).to include(extra)
  end

  it 'replaces an extra level 7 train when it is bought' do
    buyer = start_major!(game, 'LNWR', player)
    fund!(game, buyer)
    clear_trains_before_level_7s!
    remove_base_level_7s!
    extra = extra_level_7s.first
    extra_index = extra.index
    game.buy_train(buyer, extra, 750)

    replacement = extra_level_7s.first
    expect(buyer.trains).to include(extra)
    expect(replacement).not_to eq(extra)
    expect(replacement.index).to be > extra_index
    expect(replacement.variants.keys).to eq(['7+7'])
    expect(game.depot.depot_trains).to include(replacement)
  end

  it 'keeps the 4D variant on base level 7s and only adds an extra after the last one leaves' do
    clear_trains_before_level_7s!
    base = base_level_7s
    expect(base.first.variants.keys).to match_array(%w[7+7 4D])
    expect(base.first.variants['4D'][:price]).to eq(850)

    base.take(base.size - 1).each { |train| game.depot.remove_train(train) }
    remaining = base_level_7s
    expect(remaining.size).to eq(1)
    expect(remaining.first.variants.keys).to match_array(%w[7+7 4D])

    buyer = start_major!(game, 'LNWR', player)
    fund!(game, buyer)
    last = remaining.first
    last.variant = '4D'
    game.buy_train(buyer, last, 850)

    expect(extra_level_7s.map { |train| train.variants.keys }).to eq([['7+7']])
  end

  it 'inserts the spare before level 8 trains without bringing level 8 forward' do
    clear_trains_before_level_7s!
    remove_base_level_7s!
    extra = extra_level_7s.first
    level_8 = game.depot.upcoming.find { |train| train.sym == '8+8' }

    expect(game.depot.upcoming.index(extra)).to be < game.depot.upcoming.index(level_8)
    expect(game.depot.available_upcoming_trains).not_to include(level_8)
    expect(game.level8_train_available?).to be(false)

    game.phase.next! until game.phase.name == '7'

    expect(game.depot.available_upcoming_trains).to include(extra, level_8)
  end

  describe 'a trainless major forced to buy with only extra level 7s left' do
    let(:major) { start_major!(game, 'LNWR', player) }
    let(:round) do
      Engine::Round::Operating.new(
        game,
        [Engine::Game::G18OE::Step::BuyTrain],
        round_num: 2,
      )
    end
    let(:step) { round_step(round, Engine::Game::G18OE::Step::BuyTrain) }

    def prepare_extra_only!
      major
      game.fulfill_train_obligation!(major)
      game.instance_variable_set(:@first_or_complete, true)
      allow(game).to receive(:major_phase?).and_return(true)
      game.depot.upcoming.reject { |train| train.sym == '7+7' }.each { |train| game.depot.remove_train(train) }
      remove_base_level_7s!
      set_cash!(major, 50)
      set_cash!(player, 1000)
      round.entities = [major]
      round.instance_variable_set(:@current_operator, major)
      enter_round!(game, round)
    end

    it 'buys the 7+7 side' do
      prepare_extra_only!
      extra = extra_level_7s.first

      expect(step.must_buy_train?(major)).to be(true)
      expect(step.buyable_trains(major)).to eq([extra])
      expect(step.buyable_train_variants(extra, major).map { |variant| variant[:name] }).to eq(['7+7'])

      step.process_buy_train(Engine::Action::BuyTrain.new(major, train: extra, price: 750, variant: '7+7'))

      expect(major.trains).to include(extra)
      expect(extra.name).to eq('7+7')
      expect(major.cash).to eq(0)
      expect(player.cash).to eq(300)
      expect(extra_level_7s.size).to eq(1)
      expect(extra_level_7s.first).not_to eq(extra)
      expect(game.level8_train_available?).to be(false)
    end
  end

  describe 'a scenario' do
    let(:game) { new_game(%w[a b], klass: Engine::Game::G18OEUKFR::Game) }

    it 'gets an extra level 7 train after its own base count is gone' do
      clear_trains_before_level_7s!
      base = base_level_7s
      expect(base.size).to eq(4)
      base.each { |train| game.depot.remove_train(train) }

      extra = extra_level_7s.first
      expect(extra).not_to be_nil
      expect(extra.variants.keys).to eq(['7+7'])
      expect(base.map(&:id)).not_to include(extra.id)
    end
  end
end
