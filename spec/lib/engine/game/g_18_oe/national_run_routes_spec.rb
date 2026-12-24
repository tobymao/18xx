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

  def operate!(target_game, entity)
    round = target_game.operating_round(1)
    target_game.instance_variable_set(:@round, round)
    round.entities = [entity]
    round.instance_variable_set(:@current_operator, entity)
    round.setup
    round
  end

  def national_turn!(target_game, entity)
    round = operate!(target_game, entity)
    target_game.national_formation_done!(target_game.national_formation_player) while target_game.national_formation_player
    action = Engine::Action::Pass.new(entity)
    target_game.process_action(action, add_auto_actions: true).maybe_raise!
    [round, action]
  end

  def messages(target_game)
    target_game.log.map { |l| l.message.is_a?(String) ? l.message : l.message.message }
  end

  it 'saves the national revenue parts in a Run Routes auto action and pays the total' do
    game = new_game
    national = build_national!(game)
    cash = national.owner.cash
    price = national.share_price.price

    round, action = national_turn!(game, national)
    saved = JSON.parse(JSON.generate(action.to_h))
    auto = saved.fetch('auto_actions').find { |a| a['type'] == 'run_routes' }

    expect(round).to be_finished
    expect(auto).to include(
      'entity' => 'LNWR',
      'routes' => [],
      'extra_revenue' => 110,
      'subsidy' => 0,
      'extra_revenue_parts' => {
        'cities' => { 'linked' => 3, 'unlinked' => 0, 'revenue' => 80 },
        'towns' => { 'linked' => 0, 'unlinked' => 0, 'revenue' => 0 },
        'pullman' => 30,
      }
    )
    expect(national.operating_history[[game.turn, 1]].revenue).to eq(110)
    expect(national.operating_history[[game.turn, 1]].dividend.kind).to eq('payout')
    expect(national.operating_history[[game.turn, 1]].routes).to be_empty
    expect(national.owner.cash).to be > cash
    expect(national.share_price.price).to be > price
  end

  it 'logs the full revenue breakdown in live play' do
    game = new_game
    national = build_national!(game)

    national_turn!(game, national)

    expect(messages(game)).to include(
      'LNWR runs as a national (capacity 3 cities, 0 doubled, 0 towns): '\
      'cities £80 (3 linked, 0 unlinked, 0 at £60), towns £0 (0 linked, 0 unlinked, 0 at £10), Pullman £30'
    )
  end

  it 'logs the same line from the saved JSON without calculating linked cities or towns' do
    game = new_game
    national = build_national!(game)
    _, action = national_turn!(game, national)
    live_line = messages(game).grep(/LNWR runs as a national/).last
    recorded = JSON.parse(JSON.generate(action.to_h))

    replay = new_game
    replay_national = build_national!(replay)
    operate!(replay, replay_national)
    calls = Hash.new(0)
    %i[total parts city_revenue town_revenue pullman_revenue city_stops town_stops port_seas
       linked_city_values linked_town_values unlinked_city_count unlinked_town_count
       filler_city_count filler_town_count].each do |method|
      allow_any_instance_of(Engine::Game::G18OE::NationalRevenue).to receive(method).and_wrap_original do |original, *args|
        calls[method] += 1
        original.call(*args)
      end
    end
    expect(replay).not_to receive(:national_zone_hexes)
    replay.instance_variable_set(:@loading, true)
    replay.national_formation_done!(replay.national_formation_player) while replay.national_formation_player

    replay.process_action(recorded).maybe_raise!

    expect(calls).to be_empty
    expect(messages(replay).grep(/LNWR runs as a national/)).to eq([live_line])
    expect(replay_national.operating_history[[replay.turn, 1]].revenue).to eq(110)
  end
end
