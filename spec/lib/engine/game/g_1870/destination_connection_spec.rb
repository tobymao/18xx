# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1870::Game do
  describe '1870_game_end_bank' do
    it 'skips a connection run blocked under Station Marker Wars' do
      game = fixture_at_action(1346, clear_cache: true)
      game.optional_rules << :station_wars
      gmo = game.corporation_by_id('GMO')
      ic = game.corporation_by_id('IC')
      sp = game.corporation_by_id('SP')

      [gmo, ic, sp].each do |corporation|
        destination = game.destination_hex(corporation)
        corporation.tokens.find { |t| t.city&.hex == destination }&.destroy!
        destination.assign!(corporation)
      end
      game.graph.clear

      game.process_action(Engine::Action::Pass.new(gmo), add_auto_actions: true).maybe_raise!
      expect(game.round.connection_runs.keys).to eq([gmo, ic, sp])

      game.process_action(Engine::Action::Choose.new(gmo, choice: 'Map'), add_auto_actions: true).maybe_raise!
      city = game.hex_by_id('C18').tile.cities.first
      expect(city.tokens.compact.map { |t| t.corporation.id }).to eq(%w[MP GMO])

      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1870/1870_game_end_bank.json')))
      choose_index = data['actions'].index { |a| a['type'] == 'choose' && a['entity'] == 'GMO' && a['choice'] == 'Map' }
      route = Engine::Action::Base.action_from_h(data['actions'][choose_index + 1], game)
      game.process_action(route, add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Dividend.new(gmo, kind: 'payout'), add_auto_actions: true).maybe_raise!

      expect(game.round.connection_runs.keys).to eq([sp])
      expect(game.round.current_entity).to eq(sp)
      expect(game.round.active_step).to be_a(Engine::Game::G1870::Step::ConnectionToken)
      expect(game.destination_hex(ic).assigned?(ic)).to be(true)
      expect(ic.abilities).not_to be_empty

      game.process_action(Engine::Action::Choose.new(sp, choice: 'Charter'), add_auto_actions: true).maybe_raise!
      expect(game.round.connection_runs.keys).to eq([sp])
      expect(game.round.current_entity).to eq(sp)
      expect(game.round.active_step).to be_a(Engine::Game::G1870::Step::ConnectionRoute)
    end

    it 'does not recheck when the destination token does not block a waiting company' do
      game = fixture_at_action(852, clear_cache: true)
      mkt = game.corporation_by_id('MKT')
      atsf = game.corporation_by_id('ATSF')

      game.process_action(Engine::Action::Choose.new(mkt, choice: 'Map'), add_auto_actions: true).maybe_raise!
      expect(game.round.connection_runs.keys).to eq([mkt, atsf])

      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1870/1870_game_end_bank.json')))
      [854, 855].each do |id|
        action = Engine::Action::Base.action_from_h(data['actions'].find { |a| a['id'] == id }, game)
        game.process_action(action, add_auto_actions: true).maybe_raise!
      end

      expect(game.raw_actions.last['auto_actions']).to be_nil
      expect(game.round.connection_runs.keys).to eq([atsf])
      expect(game.round.current_entity).to eq(atsf)
      expect(game.round.active_step).to be_a(Engine::Game::G1870::Step::ConnectionToken)
    end

    it 'does not recheck when the blocked city is also the destination of the waiting company' do
      game = fixture_at_action(1346, clear_cache: true)
      game.optional_rules << :station_wars
      mp = game.corporation_by_id('MP')
      sp = game.corporation_by_id('SP')
      tp = game.corporation_by_id('TP')
      new_orleans = game.hex_by_id('N17')
      city = new_orleans.tile.cities.first

      [sp, tp].each do |corporation|
        corporation.tokens.find { |t| t.city == city }.destroy!
        new_orleans.assign!(corporation)
      end
      city.place_token(mp, Engine::Token.new(mp), free: true)
      game.graph.clear

      game.process_action(Engine::Action::Pass.new(game.current_entity), add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Choose.new(sp, choice: 'Map'), add_auto_actions: true).maybe_raise!

      expect(city.blocks?(tp)).to be(true)
      expect(game.round.connection_runs.keys).to eq([sp, tp])
    end

    it 'loads saved connection checks without walking from destinations' do
      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1870/1870_game_end_bank.json')))
      allow_any_instance_of(Engine::Game::G1870::Step::CheckConnection)
        .to receive(:destination?).and_raise('destination? called during load')

      expect(Engine::Game.load(data).exception).to be_nil
    end
  end
end
