# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1870::Game do
  describe '1870_game_end_bank' do
    it 'skips a connection run blocked under Station Marker Wars' do
      game = fixture_at_action(1346, clear_cache: true)
      game.optional_rules << :station_wars
      gmo = game.corporation_by_id('GMO')
      ic = game.corporation_by_id('IC')

      [gmo, ic].each do |corporation|
        destination = game.destination_hex(corporation)
        corporation.tokens.find { |t| t.city&.hex == destination }&.destroy!
        destination.assign!(corporation)
      end
      game.graph.clear

      game.process_action(Engine::Action::Pass.new(gmo), add_auto_actions: true).maybe_raise!
      expect(game.round.connection_runs.keys).to eq([gmo, ic])

      game.process_action(Engine::Action::Choose.new(gmo, choice: 'Map'), add_auto_actions: true).maybe_raise!
      city = game.hex_by_id('C18').tile.cities.first
      expect(city.tokens.compact.map { |t| t.corporation.id }).to eq(%w[MP GMO])

      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1870/1870_game_end_bank.json')))
      choose_index = data['actions'].index { |a| a['type'] == 'choose' && a['entity'] == 'GMO' && a['choice'] == 'Map' }
      route = Engine::Action::Base.action_from_h(data['actions'][choose_index + 1], game)
      game.process_action(route, add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Dividend.new(gmo, kind: 'payout'), add_auto_actions: true).maybe_raise!

      expect(game.round.connection_runs).to be_empty
      expect(game.round.steps.none? { |s| s.is_a?(Engine::Game::G1870::Step::Connection) && s.active? }).to be(true)
      expect(game.destination_hex(ic).assigned?(ic)).to be(true)
    end
  end
end
