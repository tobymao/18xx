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
    nodes = []
    allow(component).to receive(:update)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      unless props.is_a?(Hash)
        children = props
        props = {}
      end
      node = [tag, props, children]
      nodes << node
      node
    end
    component.render
    { component: component, nodes: nodes }
  end

  def render_again(rendered)
    rendered[:nodes].clear
    rendered[:component].render
    rendered
  end

  def node_text(node)
    return node.to_s if node.is_a?(String) || node.is_a?(Numeric)
    return '' unless node.is_a?(Array)
    return '' if node[0].is_a?(Class)

    Array(node[2]).map { |child| node_text(child) }.join
  end

  def node_attrs(node)
    return unless node.is_a?(Array)
    return unless node[1].is_a?(Hash)

    attrs = node[1][:attrs]
    attrs if attrs.is_a?(Hash)
  end

  def find_node(rendered, tag, id)
    rendered[:nodes].find do |node|
      attrs = node_attrs(node)
      node.is_a?(Array) && node[0] == tag && attrs && attrs[:id] == id
    end
  end

  def find_button_by_text(rendered, text)
    rendered[:nodes].find { |node| node[0] == :button && node_text(node).strip == text }
  end

  def click_button(rendered, id)
    node = find_node(rendered, :button, id)
    expect(node).not_to be_nil, "missing button ##{id}"
    node[1][:on][:click].call
    render_again(rendered)
  end

  def click_button_text(rendered, text)
    node = find_button_by_text(rendered, text)
    expect(node).not_to be_nil, "missing button #{text}"
    node[1][:on][:click].call
    render_again(rendered)
  end

  def toggle_auto_pass(rendered)
    toggle_checkbox(rendered, 'auto_pass_after')
  end

  def toggle_checkbox(rendered, id)
    node = find_node(rendered, :input, id)
    expect(node).not_to be_nil
    node[1][:on][:change].call(nil)
    render_again(rendered)
  end

  def pressed?(rendered, id)
    node = find_node(rendered, :button, id)
    expect(node).not_to be_nil, "missing button ##{id}"
    node[1][:attrs][:'aria-pressed'] == 'true'
  end

  def preview_text(rendered)
    node = rendered[:nodes].find do |n|
      attrs = node_attrs(n)
      attrs && attrs[:'aria-live'] == 'polite'
    end
    expect(node).not_to be_nil
    node_text(node)
  end

  def string_node(rendered, text)
    rendered[:nodes].find { |node| node[2] == text }
  end

  def source_button_names(rendered)
    rendered[:nodes].select do |node|
      attrs = node_attrs(node)
      node.is_a?(Array) && node[0] == :button && attrs && attrs[:id].to_s.start_with?('source_')
    end
  end

  it 'defaults to the source the old form picked, one more share than held, and describes it' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    corporation = game.corporation_by_id('N&S')
    rendered = render_component(game, corporation)

    expect(corporation.ipo_shares).to be_empty
    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to eq(%w[source_ipo source_market source_treasury])
    expect(node_text(find_node(rendered, :button, 'source_market')).strip).to eq('1 Market')
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('IPO')
    expect(pressed?(rendered, 'source_market')).to be(true)
    expect(pressed?(rendered, 'source_ipo')).to be(false)
    expect(pressed?(rendered, 'hold_1')).to be(true)
    expect(node_text(find_node(rendered, :button, 'hold_1'))).to eq('✓ 1')
    expect(find_node(rendered, :button, 'until_float')).to be_nil
    expect(preview_text(rendered)).to eq('Buys N&S from the Market until you hold 1 share.')
    expect(string_node(rendered, 'Where to buy from')).not_to be_nil
    expect(string_node(rendered, described_class::SOURCE_HELP)).not_to be_nil
    expect(find_node(rendered, :button, 'enable_auto_buy')[1][:attrs][:disabled]).to be(false)
  end

  it 'chooses sources in click order, updates the number badges and target, and toggles auto-pass' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    rendered = render_component(game, game.corporation_by_id('N&S'))

    rendered = click_button(rendered, 'source_ipo')
    expect(node_text(find_node(rendered, :button, 'source_market')).strip).to eq('1 Market')
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('2 IPO')
    expect(preview_text(rendered)).to eq('Buys N&S from the Market first, then the IPO, until you hold 1 share.')

    rendered = click_button(rendered, 'source_treasury')
    expect(node_text(find_node(rendered, :button, 'source_treasury')).strip).to eq('3 Treasury')
    expect(preview_text(rendered)).to eq(
      'Buys N&S from the Market first, then the IPO, then the Treasury, until you hold 1 share.'
    )

    rendered = click_button(rendered, 'hold_3')
    expect(pressed?(rendered, 'hold_3')).to be(true)
    expect(pressed?(rendered, 'hold_1')).to be(false)
    expect(node_text(find_node(rendered, :button, 'hold_3'))).to eq('✓ 3')

    rendered = toggle_auto_pass(rendered)
    expect(find_node(rendered, :input, 'auto_pass_after')[1][:props][:checked]).to be(true)
    expect(preview_text(rendered)).to eq(
      'Buys N&S from the Market first, then the IPO, then the Treasury, until you hold 3 shares, ' \
      'then auto-passes after it reaches the target.'
    )
  end

  it 'removes a chosen source, renumbers the rest, and lets it be added again in a new order' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    rendered = render_component(game, game.corporation_by_id('N&S'))

    rendered = click_button(rendered, 'source_ipo')
    expect(node_text(find_node(rendered, :button, 'source_market')).strip).to eq('1 Market')
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('2 IPO')

    rendered = click_button(rendered, 'source_market')
    expect(pressed?(rendered, 'source_market')).to be(false)
    expect(pressed?(rendered, 'source_ipo')).to be(true)
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('1 IPO')
    expect(preview_text(rendered)).to eq('Buys N&S from the IPO until you hold 1 share.')

    rendered = click_button(rendered, 'source_market')
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('1 IPO')
    expect(node_text(find_node(rendered, :button, 'source_market')).strip).to eq('2 Market')
    expect(preview_text(rendered)).to eq('Buys N&S from the IPO first, then the Market, until you hold 1 share.')
  end

  it 'asks for a source and disables Enable when none is chosen' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    rendered = render_component(game, game.corporation_by_id('N&S'))
    component = rendered[:component]
    actions = []
    allow(component).to receive(:process_action) { |action| actions << action }

    rendered = click_button(rendered, 'source_market')

    expect(preview_text(rendered)).to eq('Choose at least one source.')
    expect(find_node(rendered, :button, 'enable_auto_buy')[1][:attrs][:disabled]).to be(true)
    find_node(rendered, :button, 'enable_auto_buy')[1][:on][:click].call
    expect(actions).to be_empty

    rendered = click_button(rendered, 'source_treasury')
    expect(preview_text(rendered)).to eq('Buys N&S from the Treasury until you hold 1 share.')
    expect(find_node(rendered, :button, 'enable_auto_buy')[1][:attrs][:disabled]).to be(false)
  end

  it 'offers a source with no shares now so it can be chosen in advance' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    empty_game = fixture_game('public/fixtures/1830/29133.json', 23)
    corporation = empty_game.corporation_by_id('B&O')
    rendered = render_component(game, game.corporation_by_id('N&S'))
    actions = []
    allow(rendered[:component]).to receive(:process_action) { |action| actions << action }

    expect(game.corporation_by_id('N&S').ipo_shares).to be_empty
    expect(pressed?(rendered, 'source_ipo')).to be(false)
    rendered = click_button(rendered, 'source_market')
    rendered = click_button(rendered, 'source_ipo')
    expect(pressed?(rendered, 'source_ipo')).to be(true)
    expect(preview_text(rendered)).to eq('Buys N&S from the IPO until you hold 1 share.')
    find_node(rendered, :button, 'enable_auto_buy')[1][:on][:click].call
    expect(actions.first.sources).to eq([:ipo])

    empty_market = render_component(empty_game, corporation)
    expect(empty_game.share_pool.shares_by_corporation[corporation]).to be_empty
    expect(pressed?(empty_market, 'source_market')).to be(false)
    empty_market = click_button(empty_market, 'source_market')
    expect(pressed?(empty_market, 'source_market')).to be(true)
    expect(preview_text(empty_market)).to eq('Buys B&O from the IPO first, then the Market, until it floats.')
  end

  def enabled_action(rendered)
    actions = []
    allow(rendered[:component]).to receive(:process_action) { |action| actions << action }
    find_node(rendered, :button, 'enable_auto_buy')[1][:on][:click].call
    actions.first
  end

  it "does not carry another game's choices over to the same corporation" do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 200)
    rendered = render_component(game, game.corporation_by_id('SVR'), sender: game.player_by_id(18_577))
    rendered = click_button(rendered, 'source_market')

    other_game = fixture_game('public/fixtures/1862/1862_game_end_bank.json', 550)
    other = render_component(other_game, other_game.corporation_by_id('SVR'), sender: other_game.player_by_id(18_577))
    other[:component].instance_variable_set(:@buy_draft, rendered[:component].instance_variable_get(:@buy_draft))
    render_again(other)

    expect(pressed?(other, 'source_ipo')).to be(false)
    expect(preview_text(other)).to eq('Buys SVR from the Market until you hold 1 share.')
    expect(enabled_action(other).sources).to eq([:market])
  end

  it 'does not keep a corporation chosen in another game that this game does not offer' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 200)
    other_game = fixture_game('public/fixtures/1862/1862_game_end_bank.json', 550)

    rendered = render_component(other_game, game.corporation_by_id('ECR'))

    expect(preview_text(rendered)).to start_with('Buys EUR ')
    expect(enabled_action(rendered).corporation).to equal(other_game.corporation_by_id('EUR'))
  end

  it 'drops Until float once the corporation has floated' do
    game = fixture_game('public/fixtures/1830/29133.json', 23)
    rendered = render_component(game, game.corporation_by_id('B&O'), sender: game.players[2])
    rendered = click_button(rendered, 'source_market')

    later_game = fixture_game('public/fixtures/1830/29133.json', 36)
    later = render_component(later_game, later_game.corporation_by_id('B&O'), sender: later_game.players[2])
    later[:component].instance_variable_set(:@buy_draft, rendered[:component].instance_variable_get(:@buy_draft))
    render_again(later)

    expect(find_node(later, :button, 'until_float')).to be_nil
    expect(pressed?(later, 'source_market')).to be(true)
    expect(pressed?(later, 'hold_3')).to be(true)
    expect(preview_text(later)).to eq('Buys B&O from the IPO first, then the Market, until you hold 3 shares.')
    expect(enabled_action(later).until_condition).to eq(3)
  end

  it 'drops a share target the player has already reached' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    corporation = game.corporation_by_id('N&S')
    sender = game.players.first
    rendered = render_component(game, corporation, sender: sender)
    rendered = click_button(rendered, 'hold_1')
    share = game.share_pool.shares_by_corporation[corporation].first
    game.share_pool.transfer_shares(share.to_bundle, sender)
    render_again(rendered)

    expect(find_node(rendered, :button, 'hold_1')).to be_nil
    expect(pressed?(rendered, 'hold_2')).to be(true)
    expect(preview_text(rendered)).to eq('Buys N&S from the Market until you hold 2 shares.')
    expect(enabled_action(rendered).until_condition).to eq(2)
  end

  it 'shows Until float for an unfloated corporation' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    corporation = game.corporation_by_id('WStI')

    rendered = render_component(game, corporation)

    expect(corporation.floated?).to be(false)
    expect(pressed?(rendered, 'until_float')).to be(true)
    expect(node_text(find_node(rendered, :button, 'until_float'))).to eq('✓ Until float')
    expect(pressed?(rendered, 'hold_1')).to be(false)
    expect(preview_text(rendered)).to eq('Buys WStI from the Treasury until it floats.')
    expect(string_node(rendered, 'Until you hold')).not_to be_nil
    expect(string_node(rendered, "Choose the total number of shares you'll hold, not how many more to buy. " \
                                 'You hold 0 shares now. Until float stops when the corporation floats.')).not_to be_nil
  end

  it 'hides Until float for a floated corporation and selects the next share total' do
    game = fixture_game('public/fixtures/18NewEngland/73885.json', 340)
    corporation = game.corporation_by_id('D&H')

    rendered = render_component(game, corporation)

    expect(corporation.floated?).to be(true)
    expect(find_node(rendered, :button, 'until_float')).to be_nil
    expect(pressed?(rendered, 'hold_1')).to be(true)
    expect(preview_text(rendered)).to eq('Buys D&H from the IPO until you hold 1 share.')
    expect(string_node(rendered, "Choose the total number of shares you'll hold, not how many more to buy. " \
                                 'You hold 0 shares now.')).not_to be_nil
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
    expect(pressed?(rendered, 'until_float')).to be(true)
    expect(pressed?(rendered, 'hold_1')).to be(false)
    expect(preview_text(rendered)).to eq('Buys D&H from the IPO until it floats.')
  end

  it 'edits and updates a saved multi-source program' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 533)
    corporation = game.corporation_by_id('N&S')
    sender = game.current_entity
    settings = Engine::Action::ProgramBuyShares.new(
      sender,
      corporation: corporation,
      until_condition: 3,
      sources: %i[treasury ipo],
      auto_pass_after: true
    )
    rendered = render_component(game, corporation, settings: settings, sender: sender)
    actions = []
    allow(rendered[:component]).to receive(:process_action) { |action| actions << action }

    expect(node_text(find_node(rendered, :button, 'source_treasury')).strip).to eq('1 Treasury')
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('2 IPO')
    expect(pressed?(rendered, 'hold_3')).to be(true)
    expect(find_node(rendered, :input, 'auto_pass_after')[1][:props][:checked]).to be(true)
    expect(preview_text(rendered)).to eq(
      'Buys N&S from the Treasury first, then the IPO, until you hold 3 shares, ' \
      'then auto-passes after it reaches the target.'
    )
    expect(find_node(rendered, :button, 'update_auto_buy')).not_to be_nil
    expect(find_button_by_text(rendered, 'Disable')).not_to be_nil
    expect(find_node(rendered, :button, 'enable_auto_buy')).to be_nil

    rendered = click_button(rendered, 'source_market')
    rendered = click_button(rendered, 'hold_5')
    rendered = toggle_auto_pass(rendered)
    find_node(rendered, :button, 'update_auto_buy')[1][:on][:click].call

    action = actions.first
    expect(action).to be_a(Engine::Action::ProgramBuyShares)
    expect(action.corporation).to eq(corporation)
    expect(action.sources).to eq(%i[treasury ipo market])
    expect(action.until_condition).to eq(5)
    expect(action.auto_pass_after).to be(false)
    expect(action.from_market).to be(false)
  end

  it 'enables an unconditional program and describes it' do
    game = fixture_game('public/fixtures/1830/29133.json', 23)
    rendered = render_component(game, game.corporation_by_id('B&O'), sender: game.players[2])
    actions = []
    allow(rendered[:component]).to receive(:process_action) { |action| actions << action }
    expect(find_node(rendered, :input, 'buy_unconditional')[1][:props][:checked]).to be(false)

    rendered = toggle_checkbox(rendered, 'buy_unconditional')
    expect(find_node(rendered, :input, 'buy_unconditional')[1][:props][:checked]).to be(true)
    expect(find_node(rendered, :input, 'auto_pass_after')[1][:props][:checked]).to be(false)
    expect(preview_text(rendered)).to eq(
      'Buys B&O from the IPO until it floats, even when players take actions that may impact you.'
    )

    find_node(rendered, :button, 'enable_auto_buy')[1][:on][:click].call
    expect(actions.first.unconditional).to be(true)
    expect(actions.first.auto_pass_after).to be(false)
  end

  it 'shows and turns off the unconditional option of a saved program' do
    game = fixture_game('public/fixtures/1830/29133.json', 23)
    corporation = game.corporation_by_id('B&O')
    sender = game.players[2]
    settings = Engine::Action::ProgramBuyShares.new(
      sender,
      corporation: corporation,
      until_condition: 3,
      sources: %i[ipo],
      unconditional: true
    )
    rendered = render_component(game, corporation, settings: settings, sender: sender)
    actions = []
    allow(rendered[:component]).to receive(:process_action) { |action| actions << action }
    expect(find_node(rendered, :input, 'buy_unconditional')[1][:props][:checked]).to be(true)

    rendered = toggle_checkbox(rendered, 'buy_unconditional')
    find_node(rendered, :button, 'update_auto_buy')[1][:on][:click].call
    expect(actions.first.unconditional).to be(false)
  end

  it 'shows and disables a saved program in the old format' do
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
    actions = []
    allow(rendered[:component]).to receive(:process_action) { |action| actions << action }

    expect(settings.sources).to be_nil
    expect(node_text(find_node(rendered, :button, 'source_market')).strip).to eq('1 Market')
    expect(pressed?(rendered, 'source_market')).to be(true)
    expect(pressed?(rendered, 'hold_2')).to be(true)
    expect(preview_text(rendered)).to eq('Buys D&H from the Market until you hold 2 shares.')

    click_button_text(rendered, 'Disable')
    expect(actions.first).to be_a(Engine::Action::ProgramDisable)
    expect(actions.first.reason).to eq('user')
  end

  it 'does not offer treasury in titles where it cannot be bought' do
    game = fixture_game('public/fixtures/1870/1870_game_end_bank.json', 185)
    rendered = render_component(game, game.corporation_by_id('MKT'))

    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to eq(%w[source_ipo source_market])
    expect(pressed?(rendered, 'source_ipo')).to be(true)
    expect(find_node(rendered, :button, 'source_treasury')).to be_nil
    expect(preview_text(rendered)).to eq('Buys MKT from the IPO until you hold 1 share.')

    game = fixture_game('public/fixtures/1828Games/1828Games_game_end_bankrupt.json', 422)
    rendered = render_component(game, game.corporation_by_id('NYC-PRR'))
    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to eq(%w[source_ipo source_market])
    expect(find_node(rendered, :button, 'source_treasury')).to be_nil
  end

  it 'uses the IPO name when the IPO is called Treasury without a separate treasury source' do
    game = fixture_game('public/fixtures/1862/1862_game_end_stock_market.json', 737)
    rendered = render_component(game, game.corporation_by_id('WStI'))

    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to eq(%w[source_ipo source_market])
    expect(node_text(find_node(rendered, :button, 'source_ipo')).strip).to eq('1 Treasury')
    expect(find_node(rendered, :button, 'source_treasury')).to be_nil
    expect(preview_text(rendered)).to eq('Buys WStI from the Treasury until you hold 1 share.')
  end

  it 'offers treasury for 18SJ full-capitalization corporations' do
    game = fixture_game('public/fixtures/18SJ/18SJ_game_end_stock_market.json', 777)
    corporation = game.corporation_by_id('MYJ')
    rendered = render_component(game, corporation)

    expect(game.buyable_treasury_shares(corporation)).not_to be_empty
    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to include('source_treasury')
  end

  it 'does not offer treasury in 1856 when own shares are represented as IPO' do
    game = fixture_game('public/fixtures/1856/1856_game_end_bank.json', 601)
    rendered = render_component(game, game.corporation_by_id('BBG'))

    expect(find_node(rendered, :button, 'source_treasury')).to be_nil
    expect(node_text(find_node(rendered, :button, 'source_ipo'))).not_to include('Treasury')
  end

  it 'does not offer treasury for 1841 corporate holdings or IPO shares' do
    game = fixture_game('public/fixtures/1841/1841_game_end_bank.json', 148)
    rendered = render_component(game, game.corporation_by_id('SFTC'))

    expect(find_node(rendered, :button, 'source_treasury')).to be_nil
  end

  it 'does not offer reserved IPO shares in 1893 AGV' do
    game = fixture_game('public/fixtures/1893/1893_game_end_bank.json', 57)
    corporation = game.corporation_by_id('AGV')
    rendered = render_component(game, corporation)

    expect(corporation.ipo_shares).not_to be_empty
    expect(corporation.ipo_shares.none?(&:buyable)).to be(true)
    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to eq(%w[source_market])
    expect(string_node(rendered, described_class::SOURCE_HELP)).to be_nil
    expect(pressed?(rendered, 'source_market')).to be(true)
    expect(pressed?(rendered, 'until_float')).to be(true)
    expect(preview_text(rendered)).to eq('Buys AGV from the Market until it floats.')
  end

  it 'does not offer reserved IPO shares in 1871 A' do
    game = fixture_game('public/fixtures/1871/1871_game_end_final_phase.json', 90)
    corporation = game.corporation_by_id('A')
    rendered = render_component(game, corporation)

    expect(corporation.ipo_shares).not_to be_empty
    expect(corporation.ipo_shares.none?(&:buyable)).to be(true)
    expect(source_button_names(rendered).map { |node| node[1][:attrs][:id] }).to eq(%w[source_market])
    expect(pressed?(rendered, 'until_float')).to be(true)
    expect(preview_text(rendered)).to eq('Buys A from the Market until it floats.')
  end
end
