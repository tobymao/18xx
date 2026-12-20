# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'
require_relative 'route_helpers'

describe 'G18OE graph route cache' do
  include_context 'with 18OE route helpers'

  def lay_test_line!
    lay_code!('J79', 'city=revenue:20;path=a:4,b:_0;path=a:5,b:_0')
    lay_code!('K80', 'city=revenue:30,route:never;path=a:2,b:_0;path=a:3,b:_0')
    lay_code!('J81', 'town=revenue:10;path=a:0,b:_0;path=a:4,b:_0')
    lay_code!('J83', 'city=revenue:40;path=a:1,b:_0')
  end

  def station!(city, corporation)
    city.place_token(corporation, corporation.next_token, check_tokenable: false)
    game.clear_graph
  end

  before do
    lay_test_line!
    station!(c1, corp)
  end

  it 'recomputes route availability after a blocking token placement clears the graph' do
    expect(game.can_run_route?(corp)).to be(true)

    other = game.corporation_by_id('B')
    station!(c2, other)

    expect(game.can_run_route?(corp)).to be_falsey
  end

  it 'recomputes route availability after a pass-through token is removed and the graph clears' do
    other = game.corporation_by_id('B')
    station!(c2, other)
    expect(game.can_run_route?(corp)).to be_falsey

    cctc = give_company!(game.players.first, game.company_by_id('CCTC'))
    game.place_pass_through_token!(cctc, corp, c2)
    expect(game.can_run_route?(corp)).to be(true)
    expect(game.graph.route_info(corp)[:route_train_purchase]).to be(true)

    game.remove_private!(cctc)

    expect(game.can_run_route?(corp)).to be_falsey
  end

  it 'clears the token graph when another corporation clears its graph' do
    cctc = give_company!(game.players.first, game.company_by_id('CCTC'))
    game.place_pass_through_token!(cctc, corp, c3)

    token_graph = game.token_graph_for_entity(corp)
    expect(token_graph.connected_nodes(corp).keys).to include(town('J81'))

    other = game.corporation_by_id('B')
    c2.place_token(other, other.next_token, check_tokenable: false)
    game.clear_graph_for_entity(other)

    expect(token_graph.connected_nodes(corp).keys).not_to include(town('J81'))
  end
end

describe 'G18OE loading recorded run_routes' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:corp) { start_major!(game, 'LNWR', game.players.first) }
  let(:round) do
    round = enter_round!(game, game.operating_round(1))
    round.entities = [corp]
    round.instance_variable_set(:@current_operator, corp)
    round
  end
  let(:step) { round_step(round, Engine::Game::G18OE::Step::Route) }

  before do
    train = game.trains.find { |t| t.name == '3' && !t.owner.is_a?(Engine::Corporation) }
    game.buy_train(corp, train, :free)
    allow(game).to receive(:can_run_route?).and_return(false)
  end

  def set_loading_actions(*actions, strict: false)
    game.instance_variable_set(:@loading, !strict)
    game.instance_variable_set(:@loading_actions, true)
    game.instance_variable_set(:@raw_actions, [{ 'id' => 1 }])
    game.instance_variable_set(:@filtered_actions, [
      { 'id' => 1, 'type' => 'pass', 'entity' => corp.id },
      *actions,
    ])
  end

  it 'offers run_routes when the recorded next action is an empty run_routes' do
    set_loading_actions({ 'id' => 2, 'type' => 'run_routes', 'entity' => corp.id, 'routes' => [] })

    expect(step.actions(corp)).to include('run_routes')
  end

  it 'offers run_routes when the recorded next action is a non-empty run_routes' do
    set_loading_actions(
      { 'id' => 2, 'type' => 'run_routes', 'entity' => corp.id, 'routes' => [{ 'train' => '3-0' }] },
    )

    expect(step.actions(corp)).to include('run_routes')
  end

  it 'offers run_routes for a recorded run_routes during strict replay' do
    set_loading_actions({ 'id' => 2, 'type' => 'run_routes', 'entity' => corp.id, 'routes' => [] }, strict: true)

    expect(step.actions(corp)).to include('run_routes')
  end

  it 'does not offer run_routes when the recorded next action is not run_routes' do
    set_loading_actions({ 'id' => 2, 'type' => 'dividend', 'entity' => corp.id, 'kind' => 'payout' })

    expect(step.actions(corp)).to be_empty
  end

  it 'does not offer run_routes when the recorded run_routes has no routes list' do
    set_loading_actions({ 'id' => 2, 'type' => 'run_routes', 'entity' => corp.id })

    expect(step.actions(corp)).to be_empty
  end

  it 'does not offer run_routes after loading finishes' do
    set_loading_actions({ 'id' => 2, 'type' => 'run_routes', 'entity' => corp.id, 'routes' => [] })
    game.instance_variable_set(:@loading_actions, false)

    expect(step.actions(corp)).to be_empty
  end
end

describe 'G18OE loading recorded token actions' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:corp) { start_major!(game, 'LNWR', game.players.first) }
  let(:round) do
    round = enter_round!(game, game.operating_round(1))
    round.entities = [corp]
    round.instance_variable_set(:@current_operator, corp)
    round
  end
  let(:step) { round_step(round, Engine::Game::G18OE::Step::Token) }

  before do
    fund!(game, corp, 1000)
    allow(game.token_graph_for_entity(corp)).to receive(:can_token?).and_return(false)
    round.steps.each do |round_step|
      next unless round.steps.index(round_step) > round.steps.index(step)

      allow(round_step).to receive(:active?).and_return(false)
    end
  end

  def set_loading_actions(action, strict: false)
    game.instance_variable_set(:@loading, !strict)
    game.instance_variable_set(:@loading_actions, true)
    game.instance_variable_set(:@raw_actions, [{ 'id' => 1 }])
    game.instance_variable_set(:@filtered_actions, [
      { 'id' => 1, 'type' => 'pass', 'entity' => corp.id },
      action,
    ])
  end

  it 'offers the token step for a recorded pass when the graph cache no longer offers one' do
    set_loading_actions({ 'id' => 2, 'type' => 'pass', 'entity' => corp.id })

    expect(step.actions(corp)).to eq(%w[place_token pass])
  end

  it 'offers the token step for a recorded place_token during strict replay' do
    set_loading_actions({ 'id' => 2, 'type' => 'place_token', 'entity' => corp.id }, strict: true)

    expect(step.actions(corp)).to include('place_token')
  end

  it 'does not offer the token step when a later step already accepts the recorded action' do
    later = round.steps[round.steps.index(step) + 1]
    allow(later).to receive(:active?).and_return(true)
    allow(later).to receive(:actions).with(corp).and_return(['pass'])
    set_loading_actions({ 'id' => 2, 'type' => 'pass', 'entity' => corp.id })

    expect(step.actions(corp)).to be_empty
  end

  it 'offers the token step for the action currently being processed' do
    set_loading_actions({ 'id' => 2, 'type' => 'run_routes', 'entity' => corp.id, 'routes' => [] })

    expect(game.with_loading_action(Engine::Action::Pass.new(corp)) { step.actions(corp) }).to eq(%w[place_token pass])
  end

  it 'skips graph placement validation for a recorded token action during strict replay' do
    set_loading_actions({ 'id' => 2, 'type' => 'place_token', 'entity' => corp.id }, strict: true)
    hex = game.hex_by_id('Q30')
    action = Engine::Action::PlaceToken.new(corp, city: hex.tile.cities.first, slot: 0)

    expect(game.with_loading_action(action) { step.available_hex(corp, hex) }).to be(true)
  end

  it 'does not offer the token step after loading finishes' do
    set_loading_actions({ 'id' => 2, 'type' => 'pass', 'entity' => corp.id })
    game.instance_variable_set(:@loading_actions, false)

    expect(step.actions(corp)).to be_empty
  end
end
