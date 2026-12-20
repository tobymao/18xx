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

describe 'G18OE stale route cache replay' do
  let(:data) { JSON.parse(File.read(File.join(__dir__, 'fixtures', 'route_cache_replay.json'))) }

  it 'replays a recorded run_routes after the route cache is recomputed' do
    game = Engine::Game.load(data)

    expect(game.exception).to be_nil
    expect(game.raw_actions.size).to eq(262)
    expect(game.raw_actions.last).to include('type' => 'run_routes', 'entity' => 'M')
  end

  it 'runs every check during strict loading' do
    game = Engine::Game.load(data, strict: true)

    expect(game.exception).not_to be_nil
    expect(game.exception.message).to include('run_routes')
  end

  it 'still rejects the recorded run_routes during live play' do
    game = Engine::Game.load(data, at_action: 261)

    expect(game.exception).to be_nil
    expect(game.can_run_route?(game.corporation_by_id('M'))).to be_falsey

    game.process_action(data['actions'].last)

    expect(game.exception).not_to be_nil
    expect(game.exception.message).to include('No step found for action run_routes')
  end
end

describe 'G18OE truncated in-progress saved games' do
  def load_prefix(name)
    data = JSON.parse(File.read(File.join(__dir__, 'fixtures', name)))
    next_action = data.delete('next_action')
    [data, next_action]
  end

  it 'loads a saved game whose last action is a legacy token pass' do
    data, next_action = load_prefix('prefix_token_pass_seed971.json')
    game = Engine::Game.load(data)

    expect(game.exception).to be_nil
    expect(game.raw_actions.size).to eq(747)
    expect(game.log.map(&:message)).to include('LRZD passes place a token')

    game.process_action(next_action)

    expect(game.exception).to be_nil
    expect(game.raw_actions.size).to eq(748)
    expect(game.log.map(&:message)).to include('LRZD runs a 2+2 train for £50: J73-H71-F73-E70')
  end

  it 'loads a saved game whose last action is a legacy token placement' do
    data, next_action = load_prefix('prefix_token_place_stream11.json')
    game = Engine::Game.load(data)

    expect(game.exception).to be_nil
    expect(game.raw_actions.size).to eq(1996)
    expect(game.log.map(&:message)).to include('KBS places a token on N87 (Kharkov)  for £80')

    game.process_action(next_action)

    expect(game.exception).to be_nil
    expect(game.raw_actions.size).to eq(1997)
    expect(game.log.map(&:message)).to include('KBS runs a 2+2 train for £70: D83-H85-L79-N87-S84-X79')
  end

  it 'rejects a legacy token action at the end of a strict replay' do
    data, = load_prefix('prefix_token_pass_seed971.json')
    game = Engine::Game.load(data, strict: true)

    expect(game.exception).not_to be_nil
    expect(game.exception.message).to include('Blocking step Run Routes cannot process action pass at 747')
  end
end

describe 'G18OE loading recorded token actions' do
  include G18OESpecHelpers

  def setup_token_replay(strict: false)
    game = if strict
             Engine::Game::G18OE::Game.new(%w[a b c], seed: 1, strict: true)
           else
             new_game
           end
    corp = start_major!(game, 'LNWR', game.players.first)
    round = enter_round!(game, game.operating_round(1))
    round.entities = [corp]
    round.instance_variable_set(:@current_operator, corp)
    fund!(game, corp, 1000)
    train = game.trains.find { |t| t.name == '3' && !t.owner.is_a?(Engine::Corporation) }
    game.buy_train(corp, train, :free)
    allow(game.token_graph_for_entity(corp)).to receive(:can_token?).and_return(false)
    allow(game).to receive(:can_run_route?).and_return(true)
    [game, corp, round]
  end

  def recorded_action(id, type, entity, extra = {})
    { 'id' => id, 'type' => type, 'entity' => entity.id, 'entity_type' => 'corporation' }.merge(extra)
  end

  it 'replays a recorded token pass followed by a route action' do
    game, corp, = setup_token_replay
    game.initialize_actions([
                              recorded_action(1, 'pass', corp),
                              recorded_action(2, 'pass', corp),
                              recorded_action(3, 'run_routes', corp, 'routes' => []),
                            ])

    expect(game.exception).to be_nil
    expect(game.raw_actions.size).to eq(3)
    expect(game.log.map(&:message)).to include('LNWR passes place a token')
  end

  it 'lets the token step handle the pass when a later step also accepts pass' do
    game, corp, round = setup_token_replay
    later = round.steps.find { |step| step.is_a?(Engine::Game::G18OE::Step::TransferTokens) }
    allow(later).to receive(:active?).and_return(true)
    allow(later).to receive(:actions).with(corp).and_return(['pass'])

    game.initialize_actions([
                              recorded_action(1, 'pass', corp),
                              recorded_action(2, 'pass', corp),
                              recorded_action(3, 'run_routes', corp, 'routes' => []),
                            ])

    expect(game.exception).to be_nil
    expect(game.log.map(&:message)).to include('LNWR passes place a token')
  end

  it 'does not claim the pass when the following action is not a route action' do
    game, corp, = setup_token_replay
    game.initialize_actions([
                              recorded_action(1, 'pass', corp),
                              recorded_action(2, 'pass', corp),
                              recorded_action(3, 'dividend', corp, 'kind' => 'payout'),
                            ])

    expect(game.exception).not_to be_nil
    expect(game.exception.message).to include('Blocking step Run Routes cannot process action pass at 2')
  end

  it 'does not claim a trailing pass that a later step handles' do
    game, corp, = setup_token_replay
    allow(game).to receive(:can_run_route?).and_return(false)
    game.initialize_actions([
                              recorded_action(1, 'pass', corp),
                              recorded_action(2, 'pass', corp),
                            ])

    expect(game.exception).to be_nil
    expect(game.log.map(&:message)).to include('LNWR passes buy trains')
  end

  it 'does not apply the token allowance during strict loading' do
    game, corp, = setup_token_replay(strict: true)
    game.initialize_actions([
                              recorded_action(1, 'pass', corp),
                              recorded_action(2, 'pass', corp),
                              recorded_action(3, 'run_routes', corp, 'routes' => []),
                            ])

    expect(game.exception).not_to be_nil
    expect(game.exception.message).to include('pass')
  end

  it 'replays a recorded token pass after a special_buy action' do
    game, corp, = setup_token_replay
    game.initialize_actions([
                              recorded_action(1, 'special_buy', corp,
                                              'description' => 'North Sea port authority', 'cost' => 125),
                              recorded_action(2, 'pass', corp),
                              recorded_action(3, 'pass', corp),
                              recorded_action(4, 'run_routes', corp, 'routes' => []),
                            ])

    expect(game.exception).to be_nil
    expect(game.log.map(&:message)).to include('LNWR passes place a token')
  end

  it 'still rejects a token pass during live play' do
    game, corp, round = setup_token_replay
    token_step = round_step(round, Engine::Game::G18OE::Step::Token)

    game.process_action(Engine::Action::Pass.new(corp))
    expect(game.exception).to be_nil
    expect(token_step.actions(corp)).to be_empty

    game.process_action(Engine::Action::Pass.new(corp))
    expect(game.exception).not_to be_nil
    expect(game.exception.message).to include('pass')
  end
end
