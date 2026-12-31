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

  def buy_train_with_kando(bought_train = train, price = bought_train.price - 10)
    game.process_action(
      Engine::Action::BuyTrain.new(kando, train: bought_train, price: price, variant: bought_train.name)
    )
  end

  before do
    draft until game.round.operating?
    game.bank.spend(400, minor)
    game.process_action(Engine::Action::Pass.new(minor)) until game.round.active_step.is_a?(Engine::Step::BuyTrain)
  end

  { '2' => 10, '3' => 15, '4' => 20, '6' => 30 }.each do |name, discount|
    it "accepts the #{name}-train discount of the minor's owner" do
      kando.owner = minor.owner
      discounted_train = game.depot.upcoming.find { |t| t.name == name }

      buy_train_with_kando(discounted_train, discounted_train.price - discount)

      expect(game.exception).to be_nil
      expect(discounted_train.owner).to eq(minor)
    end
  end

  it 'accepts the discount when the minor can only afford the discounted price' do
    kando.owner = minor.owner
    minor.spend(minor.cash, game.bank)
    game.bank.spend(105, minor)
    discounted_train = game.depot.upcoming.find { |t| t.name == '3' }

    expect(game.round.active_step.buyable_trains(minor)).to include(discounted_train)

    buy_train_with_kando(discounted_train, 105)

    expect(game.exception).to be_nil
    expect(discounted_train.owner).to eq(minor)
    expect(minor.cash).to eq(0)
  end

  it 'accepts the discount on a train bought from another minor' do
    kando.owner = minor.owner
    seller = game.minors.find { |m| m != minor }
    seller.owner = minor.owner
    sold_train = game.depot.upcoming.find { |t| t.name == '2' }
    game.buy_train(seller, sold_train, :free)

    buy_train_with_kando(sold_train, sold_train.price - 10)

    expect(game.exception).to be_nil
    expect(sold_train.owner).to eq(minor)
  end

  it 'uses the discount only once per OR' do
    kando.owner = minor.owner
    minor.spend(minor.cash, game.bank)
    game.bank.spend(175, minor)
    buy_train_with_kando
    expect(game.exception).to be_nil

    until game.round.active_step.is_a?(Engine::Step::BuyTrain) &&
          game.current_entity.owner == kando.owner && game.current_entity != minor
      game.process_action(Engine::Action::Pass.new(game.current_entity))
    end
    next_minor = game.current_entity
    next_minor.spend(next_minor.cash, game.bank)
    game.bank.spend(105, next_minor)
    other_train = game.depot.upcoming.find { |t| t.name == '3' }

    expect(game.round.actions_for(kando)).not_to include('buy_train')
    expect(game.round.active_step.buyable_trains(next_minor)).not_to include(other_train)

    buy_train_with_kando(other_train, 105)

    expect(game.exception).to be_a(Engine::GameError)
    expect(other_train.owner).to eq(game.depot)
  end

  it "refuses the discount of another player's company" do
    kando.owner = game.players.find { |player| player != minor.owner }

    expect(game.round.actions_for(kando)).not_to include('buy_train')
    expect(buy_train_with_kando.exception).to be_a(Engine::GameError)
    expect(train.owner).to eq(game.depot)
  end
end
