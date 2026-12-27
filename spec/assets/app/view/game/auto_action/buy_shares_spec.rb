# frozen_string_literal: true

require 'spec_helper'
require 'view/game/corporation'
require 'view/game/auto_action/buy_shares'

describe View::Game::AutoAction::BuyShares do
  def fixture_game(path, action)
    data = JSON.parse(File.read(path))
    Engine::Game.load(data, at_action: action, strict: true).maybe_raise!
  end

  def render_component(game, corporation, settings: nil, sender: nil)
    sender ||= game.current_entity.player? ? game.current_entity : game.players.first
    component = described_class.new(nil, game: game, sender: sender, settings: settings)
    component.instance_variable_set(:@buy_corporation, corporation)
    rendered_inputs = []
    allow(component).to receive(:render_input) do |label, **kwargs|
      rendered_inputs << { label: label }.merge(kwargs)
      [label, kwargs[:id]]
    end
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      [tag, props, children]
    end
    component.render
    rendered_inputs
  end

  def input(rendered, id)
    rendered.find { |record| record[:id] == id }
  end

  def input_ids(rendered)
    rendered.map { |record| record[:id] }
  end

  def option_nodes(rendered, id)
    record = input(rendered, id)
    record[:children] || []
  end

  def option_values(rendered, id)
    option_nodes(rendered, id).map { |node| node[1][:attrs][:value] }
  end

  def option_labels(rendered, id)
    option_nodes(rendered, id).map { |node| node[2] }
  end

  def selected_value(rendered, id)
    node = option_nodes(rendered, id).find { |option| option[1][:attrs][:selected] }
    node && node[1][:attrs][:value]
  end

  def labels(rendered)
    rendered.map { |record| record[:label] }
  end

  it 'offers a treasury source for separate treasury shares' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    rendered = render_component(game, game.corporation_by_id('N&S'))

    expect(option_values(rendered, 'source_1')).to eq(%w[market treasury])
    expect(option_labels(rendered, 'source_1')).to eq(%w[Market Treasury])
    expect(input_ids(rendered)).to include('source_1', 'source_2', 'shares', 'until_shares')
    expect(input_ids(rendered)).not_to include('float')
    expect(selected_value(rendered, 'source_1')).to eq('market')
  end

  it 'keeps treasury-as-IPO shares as the IPO source without a separate treasury option' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 737)
    rendered = render_component(game, game.corporation_by_id('WStI'))

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo market])
    expect(option_labels(rendered, 'source_1')).to eq(%w[Treasury Market])
    expect(selected_value(rendered, 'source_1')).to eq('ipo')
  end

  it 'offers treasury shares while an operating round is running' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 242)
    corporation = game.corporation_by_id('NYNHH')

    expect(game.round.stock?).to be(false)
    expect(corporation.ipo_shares).to be_empty
    expect(game.share_pool.shares_by_corporation[corporation]).to be_empty
    expect(corporation.treasury_shares.select(&:buyable)).not_to be_empty

    rendered = render_component(game, corporation, sender: game.players.first)

    expect(option_values(rendered, 'corporation')).to include('NYNHH')
    expect(option_values(rendered, 'source_1')).to eq(%w[treasury])
    expect(selected_value(rendered, 'source_1')).to eq('treasury')
  end

  it 'labels a single available source as Buy from' do
    game = fixture_game('public/fixtures/1870/1870_game_end_bank.json', 185)
    rendered = render_component(game, game.corporation_by_id('MKT'))

    expect(labels(rendered)).to include('Buy from')
    expect(labels(rendered)).not_to include('First source')
  end

  it 'does not offer reserved IPO shares in 1893 AGV' do
    game = fixture_game('public/fixtures/1893/1893_game_end_bank.json', 57)
    corporation = game.corporation_by_id('AGV')

    rendered = render_component(game, corporation)

    expect(corporation.ipo_shares).not_to be_empty
    expect(corporation.ipo_shares.none?(&:buyable)).to be(true)
    expect(option_values(rendered, 'source_1')).to eq(%w[market])
    expect(selected_value(rendered, 'source_1')).to eq('market')
    expect(input(rendered, 'source_1')[:label]).to eq('Buy from')
  end

  it 'does not offer reserved IPO shares in 1871 A' do
    game = fixture_game('public/fixtures/1871/1871_game_end_final_phase.json', 90)
    corporation = game.corporation_by_id('A')

    rendered = render_component(game, corporation)

    expect(corporation.ipo_shares).not_to be_empty
    expect(corporation.ipo_shares.none?(&:buyable)).to be(true)
    expect(option_values(rendered, 'source_1')).to eq(%w[market])
    expect(selected_value(rendered, 'source_1')).to eq('market')
    expect(input(rendered, 'source_1')[:label]).to eq('Buy from')
  end

  it 'offers IPO, market, and treasury sources in preference slots' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    rendered = render_component(game, game.corporation_by_id('D&H'))

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo market treasury])
    expect(option_values(rendered, 'source_2')).to eq(['', 'ipo', 'market', 'treasury'])
    expect(option_values(rendered, 'source_3')).to eq(['', 'ipo', 'market', 'treasury'])
    expect(selected_value(rendered, 'source_1')).to eq('ipo')
    expect(selected_value(rendered, 'source_2')).to be_nil
    expect(labels(rendered)).to include('First source', 'Second source', 'Third source')
  end

  it 'keys source selects by corporation so a corporation change resets them' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    dh = render_component(game, game.corporation_by_id('D&H'))
    cvt = render_component(game, game.corporation_by_id('CVT'))

    expect(input(dh, 'source_2')[:key]).to eq('D&H_source_2')
    expect(input(dh, 'source_3')[:key]).to eq('D&H_source_3')
    expect(input(cvt, 'source_2')[:key]).to eq('CVT_source_2')
    expect(input(cvt, 'source_3')[:key]).to eq('CVT_source_3')
  end

  it 'shows Until float for an unfloated corporation' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    corporation = game.corporation_by_id('WStI')

    rendered = render_component(game, corporation)

    expect(corporation.floated?).to be(false)
    expect(input_ids(rendered)).to include('float', 'shares')
    expect(input(rendered, 'float')[:attrs][:checked]).to be(true)
    expect(input(rendered, 'shares')[:attrs][:checked]).to be(false)
  end

  it 'hides Until float for a floated corporation and selects the share target' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    corporation = game.corporation_by_id('D&H')
    owned = game.current_entity.num_shares_of(corporation, ceil: false)

    rendered = render_component(game, corporation)

    expect(corporation.floated?).to be(true)
    expect(input_ids(rendered)).not_to include('float')
    expect(input(rendered, 'shares')[:attrs][:checked]).to be(true)
    expect(input(rendered, 'until_shares')[:attrs][:value]).to eq(owned + 1)
  end

  it 'shows Until float for a floated corporation whose saved program uses it' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    corporation = game.corporation_by_id('D&H')
    sender = game.current_entity
    settings = Engine::Action::ProgramBuyShares.new(
      sender,
      corporation: corporation,
      until_condition: 'float',
      sources: [:ipo]
    )

    rendered = render_component(game, corporation, settings: settings, sender: sender)

    expect(corporation.floated?).to be(true)
    expect(input_ids(rendered)).to include('float', 'shares')
    expect(input(rendered, 'float')[:attrs][:checked]).to be(true)
    expect(input(rendered, 'shares')[:attrs][:checked]).to be(false)
  end

  it 'shows a saved multi-source order' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    corporation = game.corporation_by_id('D&H')
    sender = game.current_entity
    settings = Engine::Action::ProgramBuyShares.new(
      sender,
      corporation: corporation,
      until_condition: 2,
      sources: %i[treasury market]
    )
    rendered = render_component(game, corporation, settings: settings, sender: sender)

    expect(selected_value(rendered, 'source_1')).to eq('treasury')
    expect(selected_value(rendered, 'source_2')).to eq('market')
    expect(selected_value(rendered, 'source_3')).to be_nil
    expect(input(rendered, 'shares')[:attrs][:checked]).to be(true)
    expect(input(rendered, 'until_shares')[:attrs][:value]).to eq(2)
  end

  it 'shows an old saved program as a single selected source' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    corporation = game.corporation_by_id('D&H')
    sender = game.current_entity
    settings = Engine::Action::ProgramBuyShares.new(
      sender,
      corporation: corporation,
      until_condition: 2,
      from_market: true
    )
    rendered = render_component(game, corporation, settings: settings, sender: sender)

    expect(settings.sources).to be_nil
    expect(selected_value(rendered, 'source_1')).to eq('market')
    expect(selected_value(rendered, 'source_2')).to be_nil
  end

  it 'does not offer treasury in 1870 during a stock round' do
    game = fixture_game('public/fixtures/1870/1870_game_end_bank.json', 185)
    corporation = game.corporation_by_id('MKT')

    expect(game.round.stock?).to be(true)
    expect(corporation.treasury_shares).not_to be_empty

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo])
    expect(option_labels(rendered, 'source_1')).to eq(%w[IPO])
    expect(option_labels(rendered, 'source_1')).not_to include('Treasury')
  end

  it 'does not offer treasury in 1870 during an operating round' do
    game = fixture_game('public/fixtures/1870/1870_game_end_bank.json', 130)
    corporation = game.corporation_by_id('SLSF')

    expect(game.round.stock?).to be(false)
    expect(corporation.ipo_shares.any?(&:buyable)).to be(true)
    expect(corporation.treasury_shares).not_to be_empty

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo])
    expect(option_labels(rendered, 'source_1')).to eq(%w[IPO])
    expect(option_labels(rendered, 'source_1')).not_to include('Treasury')
  end

  it 'does not offer treasury in 1828 during a stock round' do
    game = fixture_game('public/fixtures/1828Games/1828Games_game_end_bankrupt.json', 422)
    corporation = game.corporation_by_id('NYC-PRR')

    expect(game.round.stock?).to be(true)
    expect(corporation.treasury_shares.any? { |share| !share.buyable }).to be(true)

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo market])
    expect(option_labels(rendered, 'source_1')).to eq(%w[IPO Market])
    expect(option_values(rendered, 'source_1')).not_to include('treasury')
  end

  it 'does not offer treasury in 1828 during an operating round' do
    game = fixture_game('public/fixtures/1828Games/1828Games_game_end_bankrupt.json', 437)
    corporation = game.corporation_by_id('NYC-PRR')

    expect(game.round.stock?).to be(false)
    expect(corporation.treasury_shares.any? { |share| !share.buyable }).to be(true)

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo market])
    expect(option_labels(rendered, 'source_1')).to eq(%w[IPO Market])
    expect(option_values(rendered, 'source_1')).not_to include('treasury')
  end

  it 'offers treasury to a full-capitalization 18SJ corporation' do
    game = fixture_game('public/fixtures/18SJ/18SJ_game_end_stock_market.json', 777)
    corporation = game.corporation_by_id('MYJ')

    expect(game.round.stock?).to be(false)
    expect(corporation.ipo_is_treasury?).to be(false)
    expect(game.buyable_treasury_shares(corporation)).not_to be_empty

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).to include('treasury')
    expect(option_labels(rendered, 'source_1')).to include('Treasury')
  end

  it 'does not offer treasury in 1856 when own shares are represented as IPO' do
    game = fixture_game('public/fixtures/1856/1856_game_end_bank.json', 601)
    corporation = game.corporation_by_id('BBG')

    expect(corporation.treasury_shares).not_to be_empty

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).to eq(%w[ipo])
    expect(option_labels(rendered, 'source_1')).to eq(%w[IPO])
    expect(option_labels(rendered, 'source_1')).not_to include('Treasury')
  end

  it 'does not offer treasury for 1841 corporate holdings or IPO shares' do
    game = fixture_game('public/fixtures/1841/1841_game_end_bank.json', 148)
    corporation = game.corporation_by_id('SFTC')

    expect(corporation.corporate_shares).not_to be_empty

    rendered = render_component(game, corporation)

    expect(option_values(rendered, 'source_1')).not_to include('treasury')
    expect(option_labels(rendered, 'source_1')).not_to include('Treasury')
  end
end
