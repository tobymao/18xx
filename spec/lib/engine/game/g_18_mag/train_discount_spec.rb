# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Mag::Game do
  let(:game) { described_class.new(%w[a b c], optional_rules: [:supporters]) }
  let(:minor) { game.current_entity }
  let(:kando) { game.company_by_id('KK') }
  let(:train) { game.depot.upcoming.first }

  def draft
    selection = game.round.active_step.available.first
    type = %i[minor corporation company].find { |t| selection.public_send("#{t}?") }
    game.process_action(Engine::Action::Bid.new(game.current_entity, **{ type => selection }, price: 0))
  end

  def buy_train_with_kando
    game.process_action(Engine::Action::BuyTrain.new(kando, train: train, price: train.price - 10))
  end

  before do
    draft until game.round.operating?
    game.bank.spend(100, minor)
    game.process_action(Engine::Action::Pass.new(minor)) until game.round.active_step.is_a?(Engine::Step::BuyTrain)
  end

  it "accepts the discount of the minor's owner" do
    kando.owner = minor.owner
    buyer = minor

    expect(buy_train_with_kando.exception).to be_nil
    expect(train.owner).to eq(buyer)
  end

  { '2' => 70, '3' => 105, '4' => 180, '6' => 290 }.each do |name, price|
    it "sells a #{name}-train to a minor that can only afford the discounted price" do
      kando.owner = minor.owner
      minor.set_cash(price, game.bank)
      discounted_train = game.depot.upcoming.find { |t| t.name == name }

      game.process_action(Engine::Action::BuyTrain.new(kando, train: discounted_train, price: price))

      expect(game.exception).to be_nil
      expect(discounted_train.owner).to eq(minor)
      expect(minor.cash).to eq(0)
    end
  end

  it 'gives the discount only once per OR' do
    kando.owner = minor.owner
    minor.trains.clear
    minor.set_cash(175, game.bank)

    buy_train_with_kando

    expect(minor.cash).to eq(105)
    expect(game.round.actions_for(kando)).not_to include('buy_train')
    expect(game.round.active_step.buyable_trains(minor).map(&:name)).not_to include('3')
  end

  it "refuses the discount of another player's company" do
    kando.owner = game.players.find { |player| player != minor.owner }

    expect(game.round.actions_for(kando)).not_to include('buy_train')
    expect(buy_train_with_kando.exception).to be_a(Engine::GameError)
    expect(train.owner).to eq(game.depot)
  end
end
