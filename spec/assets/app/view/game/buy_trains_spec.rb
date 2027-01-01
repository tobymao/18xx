# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/buy_trains'
require 'view/game/choose'

describe View::Game::BuyTrains do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:lnwr) { fund!(game, start_major!(game, 'LNWR', player), 500) }
  let(:gwr) { fund!(game, start_major!(game, 'GWR', player), 500) }
  let(:nodes) { [] }
  let(:component) { described_class.new(nil, game: game) }
  let(:round) do
    Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::NationalBuyTrains], round_num: 1)
  end

  def train_named(name)
    game.depot.upcoming.find { |t| t.name == name }
  end

  def strings(node)
    node.is_a?(Array) ? node.flat_map { |part| strings(part) } : [node].select { |part| part.is_a?(String) }
  end

  def exchange_click(label)
    row = nodes.find { |_, props, _| props.is_a?(Array) && strings(props).include?(label) }
    row[1].find { |child| child.is_a?(Array) && child[0] == 'button.no_margin' }[1][:on][:click]
  end

  before do
    owned = train_named('2+2')
    game.buy_train(lnwr, owned, :free)
    owned.rusted = true
    five = train_named('5')
    game.buy_train(gwr, five, :free)
    works = train_named('3')
    works.rusted = true
    game.depot.reclaim_train(works)
    game.phase.next! until game.phase.name == '5'
    game.form_national!(lnwr)
    round.entities = [lnwr]
    round.instance_variable_set(:@current_operator, lnwr)
    enter_round!(game, round)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:process_action) { |action| round.process_action(action) }
    allow(component).to receive(:store)
    game.singleton_class.send(:public, :president_assisted_buy, :info_train_name, :info_train_price)
  end

  it 'names the selling railroad on an upgrade exchange line' do
    component.render

    expect(nodes.flat_map { |node| strings(node) }).to include('2+2 -> 5 from GWR ')
  end

  it 'names The Discard on a Works swap line and shows no price for a free exchange' do
    component.render

    texts = nodes.flat_map { |node| strings(node) }
    expect(texts).to include('2+2 -> 3 from The Discard ')
    expect(texts.grep(/ -> /).grep(/£/)).to be_empty
  end

  it 'lists the rusted Works train in Available Trains at zero' do
    component.render
    index = nodes.index { |tag, _, children| tag == 'div.nowrap' && children == 'The Discard' }

    expect(nodes[index - 1].last).to eq('3')
    expect(nodes[index + 1].last).to eq('£0')
  end

  it 'processes the upgrade when its Exchange button is clicked' do
    component.render
    exchange_click('2+2 -> 5 from GWR ').call

    expect(lnwr.trains.map(&:name)).to include('5')
  end
end

describe View::Game::BuyTrains, 'an 1822 L to 2 exchange' do
  let(:nodes) { [] }
  let(:component) { described_class.new(nil, game: game) }

  def strings(node)
    node.is_a?(Array) ? node.flat_map { |part| strings(part) } : [node].select { |part| part.is_a?(String) }
  end

  let(:game) { Engine::Game::G1822::Game.new(%w[a b c], seed: 1) }
  let(:corporation) { game.corporations.find { |c| c.type == :major } }
  let(:round) { Engine::Round::Operating.new(game, [Engine::Game::G1822::Step::BuyTrain], round_num: 1) }

  before do
    game.bank.spend(500, corporation)
    game.buy_train(corporation, game.depot.upcoming.find { |t| t.name == 'L' }, :free)
    round.entities = [corporation]
    round.instance_variable_set(:@current_operator, corporation)
    game.instance_variable_set(:@round, round)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:store)
    game.singleton_class.send(:public, :president_assisted_buy, :info_train_name, :info_train_price)
  end

  it 'names no seller for the corporation own L' do
    component.render

    price = game.format_currency(Engine::Game::G1822::Game::UPGRADE_COST_L_TO_2)
    expect(nodes.flat_map { |node| strings(node) }).to include("L -> 2 #{price} ")
  end
end

describe View::Game::BuyTrains, 'a forced conversion (§11.6.4)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:lnwr) { start_major!(game, 'LNWR', player) }
  let(:nodes) { [] }
  let(:component) { described_class.new(nil, game: game) }
  let(:round) do
    Engine::Round::Operating.new(
      game,
      [Engine::Game::G18OE::Step::BuyTrain, Engine::Game::G18OE::Step::NationalBuyTrains],
      round_num: 2,
    )
  end

  def strings(node)
    node.is_a?(Array) ? node.flat_map { |part| strings(part) } : [node].select { |part| part.is_a?(String) }
  end

  before do
    [lnwr, player].each { |entity| entity.spend(entity.cash, game.bank) }
    game.fulfill_train_obligation!(lnwr)
    game.instance_variable_set(:@first_or_complete, true)
    game.depot.upcoming.select { |t| t.name == '2+2' }.each { |t| game.depot.remove_train(t) }
    allow(game).to receive(:major_phase?).and_return(true)
    round.entities = [lnwr]
    round.instance_variable_set(:@current_operator, lnwr)
    enter_round!(game, round)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:store)
    game.singleton_class.send(:public, :president_assisted_buy, :info_train_name, :info_train_price)
  end

  it 'never offers bankruptcy for a major' do
    component.render

    expect(nodes.flat_map { |node| strings(node) }.join(' ')).not_to include('declare bankruptcy')
  end

  it 'hides the president contribution while the major must convert' do
    component.render

    expect(nodes.flat_map { |node| strings(node) }.join(' ')).not_to include('must contribute')
  end

  it 'shows the president contribution when the president can pay' do
    game.bank.spend(200, player)
    component.render

    expect(nodes.flat_map { |node| strings(node) }.join(' ')).to include("#{player.name} must contribute £200")
  end

  it 'names the shortfall the president cannot cover' do
    expect(round.active_step.choice_name).to eq("#{player.name} cannot cover LNWR's £200 shortfall for the cheapest train")
  end

  it 'offers the conversion as a Choose button that converts the major' do
    choose = View::Game::Choose.new(nil, game: game)
    choose_nodes = []
    allow(choose).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      choose_nodes << node
      node
    end
    allow(choose).to receive(:store)
    allow(choose).to receive(:process_action) { |action| round.process_action(action) }
    choose.render

    button = choose_nodes.find { |tag, _, children| tag == 'button' && children == 'Convert LNWR to a national' }
    expect(button).not_to be_nil

    button[1][:on][:click].call

    expect(game.national?(lnwr)).to be(true)
  end
end

describe View::Game::BuyTrains, 'train discounts' do
  def load_game(fixture, at_action)
    data = JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json"))
    game = Engine::Game.load(data, at_action: at_action)
    game.singleton_class.send(:public, :president_assisted_buy, :info_train_name, :info_train_price, :train_purchase_name)
    game
  end

  def buy_first_depot_train(game, company, **needs)
    component = described_class.new(nil, game: game, selected_company: company, **needs)
    nodes = []
    submitted = nil
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:store)
    allow(component).to receive(:process_action) { |action| submitted = action }
    component.render
    nodes.find { |tag, _, children| tag == 'button.no_margin' && children == 'Buy' }[1][:on][:click].call
    submitted
  end

  context 'when the corporation has a discount in 18Norway' do
    let(:game) { load_game('18Norway/18_norway_buy_ship', 21) }

    it 'offers the discounted price' do
      action = buy_first_depot_train(game, nil)

      expect([action.entity, action.price]).to eq([game.current_entity, 72])
    end

    it 'keeps the discount while a company without one is selected' do
      company = game.companies.find { |c| c.owner == game.current_entity.owner }
      action = buy_first_depot_train(game, company)

      expect(company).not_to be_nil
      expect([action.entity, action.price]).to eq([game.current_entity, 72])
    end
  end

  context 'when buying in a stock round in 1877' do
    let(:game) { load_game('1877Venezuela/1877Venezuela_game_end_bankrupt', 13) }

    it 'offers the list price' do
      corporation = game.corporation_by_id('BPC')
      action = buy_first_depot_train(game, nil, corporation: corporation)

      expect([action.entity, action.price]).to eq([corporation, 100])
    end
  end

  context 'when a company has a discount in 18AL' do
    let(:game) { load_game('18AL/4714', 232) }

    it 'buys as the company at the discounted price while it is selected' do
      company = game.company_by_id('NDY')
      action = buy_first_depot_train(game, company)

      expect([action.entity, action.price]).to eq([company, 225])
    end

    it 'buys as the corporation at the list price while it is not selected' do
      action = buy_first_depot_train(game, nil)

      expect([action.entity, action.price]).to eq([game.current_entity, 450])
    end
  end
end

describe View::Game::BuyTrains, 'the upcoming trains card' do
  def rendered_components(fixture, at_action, **needs)
    game = Engine::Game.load(JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json")), at_action: at_action)
    game.singleton_class.send(:public, :president_assisted_buy, :train_purchase_name)
    component = described_class.new(nil, game: game, **needs.transform_values { |id| game.corporation_by_id(id) })
    tags = []
    allow(component).to receive(:h) { |tag, *_| tags << tag }
    allow(component).to receive(:store)
    component.render
    tags
  end

  it 'is shown when buying in an operating round' do
    expect(rendered_components('1889/314', 23)).to include(View::Game::TrainSchedule)
  end

  it 'is left to the stock round page when buying in a stock round' do
    tags = rendered_components('1877Venezuela/1877Venezuela_game_end_bankrupt', 13, corporation: 'BPC')

    expect(tags).to include('div#buy_trains')
    expect(tags).not_to include(View::Game::TrainSchedule)
  end
end
