# frozen_string_literal: true

require 'json'
require 'spec_helper'
require_relative 'helpers'

describe 'G18OE saved national revenue' do
  include G18OESpecHelpers

  def build_national!(target_game)
    player = target_game.players.first
    major = fund!(target_game, start_major!(target_game, 'LNWR', player), 500)
    target_game.phase.next! until target_game.phase.name == '4'
    train = target_game.depot.upcoming.find { |t| t.name == '3' }
    target_game.buy_train(major, train, :free)
    target_game.form_national!(major)
    major
  end

  def operate!(target_game, entity, round_num: 1)
    round = target_game.operating_round(round_num)
    target_game.instance_variable_set(:@round, round)
    round.entities = [entity]
    round.instance_variable_set(:@current_operator, entity)
    round.setup
    round
  end

  def national_turn!(target_game, entity, round_num: 1)
    round = operate!(target_game, entity, round_num: round_num)
    action = Engine::Action::Pass.new(entity)
    target_game.process_action(action, add_auto_actions: true).maybe_raise!
    [round, action]
  end

  it 'saves the national revenue in a Run Routes auto action and pays it out' do
    game = new_game
    national = build_national!(game)
    expected = game.national_revenue(national).total
    cash = national.owner.cash
    price = national.share_price.price

    round, action = national_turn!(game, national)
    saved = JSON.parse(JSON.generate(action.to_h))
    auto = saved.fetch('auto_actions').find { |a| a['type'] == 'run_routes' }

    expect(round).to be_finished
    expect(expected).to be > 0
    expect(auto).to include('entity' => 'LNWR', 'routes' => [], 'extra_revenue' => expected, 'subsidy' => 0)
    expect(national.operating_history[[game.turn, 1]].revenue).to eq(expected)
    expect(national.operating_history[[game.turn, 1]].dividend.kind).to eq('payout')
    expect(national.operating_history[[game.turn, 1]].routes).to be_empty
    expect(national.owner.cash).to be > cash
    expect(national.share_price.price).to be > price
    expect(game.log.map(&:message))
      .to include("LNWR runs as a national (capacity 3 cities, 0 doubled, 0 towns): £#{expected}")
  end

  it 'loads a national revenue from the saved action without calculating it' do
    game = new_game
    national = build_national!(game)
    _, action = national_turn!(game, national)
    recorded = JSON.parse(JSON.generate(action.to_h))
    auto = recorded.fetch('auto_actions').find { |a| a['type'] == 'run_routes' }
    auto['extra_revenue'] = 123

    replay = new_game
    replay_national = build_national!(replay)
    calls = Hash.new(0)
    %i[total city_revenue town_revenue pullman_revenue city_stops town_stops port_seas].each do |method|
      allow_any_instance_of(Engine::Game::G18OE::NationalRevenue).to receive(method).and_wrap_original do |original, *args|
        calls[method] += 1
        original.call(*args)
      end
    end
    replay.instance_variable_set(:@loading, true)
    operate!(replay, replay_national)
    replay.process_action(recorded).maybe_raise!

    expect(calls).to be_empty
    expect(replay_national.operating_history[[replay.turn, 1]].revenue).to eq(123)
    expect(replay.log.map(&:message))
      .to include('LNWR runs as a national (capacity 3 cities, 0 doubled, 0 towns): £123')
  end

  it 'refuses a wrong national revenue when validating auto actions' do
    game = new_game
    national = build_national!(game)
    _, action = national_turn!(game, national)
    recorded = JSON.parse(JSON.generate(action.to_h))

    replay = new_game
    replay_national = build_national!(replay)
    operate!(replay, replay_national)
    replay.process_action(recorded, validate_auto_actions: true).maybe_raise!
    expect(replay.exception).to be_nil

    tampered = JSON.parse(JSON.generate(recorded))
    auto = tampered.fetch('auto_actions').find { |a| a['type'] == 'run_routes' }
    auto['extra_revenue'] += 1
    refused = new_game
    refused_national = build_national!(refused)
    operate!(refused, refused_national)

    expect { refused.process_action(tampered, validate_auto_actions: true).maybe_raise! }
      .to raise_error(Engine::GameError, /Auto actions do not match/)
  end

  it 'repeats the saved revenue in the abbreviated final operating round' do
    game = new_game
    national = build_national!(game)
    _, action = national_turn!(game, national)
    run = action.auto_actions.find { |a| a.type == 'run_routes' }
    info = national.operating_history.values.last
    game.instance_variable_set(:@turn, 3)
    game.instance_variable_set(:@final_turn, 3)
    game.instance_variable_set(:@operating_rounds, 2)
    national.operating_history[[3, 1]] = info
    cash = national.owner.cash

    final_round = game.operating_round(2)
    game.instance_variable_set(:@round, final_round)
    final_round.entities = [national]
    final_round.instance_variable_set(:@current_operator, national)
    calls = 0
    allow_any_instance_of(Engine::Game::G18OE::NationalRevenue).to receive(:total).and_wrap_original do |original, *args|
      calls += 1
      original.call(*args)
    end
    final_round.setup

    expect(game.repeat_last_revenue?(national)).to be(true)
    expect(round_step(final_round, Engine::Game::G18OE::Step::Route).actions(national)).to eq([])
    expect(national.operating_history[[3, 2]].revenue).to eq(run.extra_revenue)
    expect(national.operating_history[[3, 2]].dividend.kind).to eq(info.dividend.kind)
    expect(national.owner.cash).to be > cash
    expect(calls).to eq(0)
  end
end
