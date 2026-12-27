# frozen_string_literal: true

require 'spec_helper'
require 'view/game/corporation'
require 'view/game/auto_action/buy_shares'

describe View::Game::AutoAction::BuyShares do
  def fixture_game(path, action)
    data = JSON.parse(File.read(path))
    Engine::Game.load(data, at_action: action, strict: true).maybe_raise!
  end

  def render_component(game, corporation, sender: nil)
    sender ||= game.current_entity.player? ? game.current_entity : game.current_entity.player
    component = described_class.new(nil, game: game, sender: sender, settings: nil)
    component.instance_variable_set(:@buy_corporation, corporation)
    rendered_inputs = []
    options = []
    allow(component).to receive(:render_input) do |label, **kwargs|
      rendered_inputs << { label: label }.merge(kwargs)
      [label, kwargs[:id]]
    end
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      options << props[:attrs][:value] if tag == :option
      [tag, props, children]
    end
    component.render
    { rendered_inputs: rendered_inputs, options: options }
  end

  def input_ids(rendered)
    rendered[:rendered_inputs].map { |input| input[:id] }
  end

  def labels(rendered)
    rendered[:rendered_inputs].map { |input| input[:label] }
  end

  it 'offers a treasury option for separate treasury shares' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    rendered = render_component(game, game.corporation_by_id('N&S'))

    expect(input_ids(rendered)).to include('buy_market', 'buy_treasury')
    expect(input_ids(rendered)).not_to include('buy_ipo')
  end

  it 'keeps showing treasury-as-IPO shares as the IPO option' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 737)
    rendered = render_component(game, game.corporation_by_id('WStI'))

    expect(input_ids(rendered)).to include('buy_ipo', 'buy_market')
    expect(input_ids(rendered)).not_to include('buy_treasury')
    expect(labels(rendered)).to include('Buy from Treasury until at ')
  end

  it 'lists a treasury-only corporation' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 476)
    rendered = render_component(game, game.corporation_by_id('B&A'))

    expect(rendered[:options]).to include('B&A')
    expect(input_ids(rendered)).to include('buy_treasury')
    expect(input_ids(rendered)).not_to include('buy_ipo', 'buy_market')
  end

  it 'offers treasury alongside IPO and market shares' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    rendered = render_component(game, game.corporation_by_id('D&H'))

    expect(input_ids(rendered)).to include('buy_ipo', 'buy_market', 'buy_treasury')
  end

  it 'lists treasury shares while an operating round is running' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 242)
    corporation = game.corporation_by_id('NYNHH')

    expect(game.round.stock?).to be(false)
    expect(corporation.ipo_shares).to be_empty
    expect(game.share_pool.shares_by_corporation[corporation]).to be_empty
    expect(corporation.treasury_shares.select(&:buyable)).not_to be_empty

    rendered = render_component(game, corporation, sender: game.players.first)

    expect(rendered[:options]).to include('NYNHH')
    expect(input_ids(rendered)).to include('buy_treasury')
    expect(input_ids(rendered)).not_to include('buy_ipo', 'buy_market')
  end

  it 'does not offer treasury for a corporation whose treasury is its IPO' do
    game = fixture_game('public/fixtures/1870/34110.json', 9)
    rendered = render_component(game, game.corporation_by_id('SLSF'))

    expect(input_ids(rendered)).to include('buy_ipo')
    expect(input_ids(rendered)).not_to include('buy_treasury')
  end
end
