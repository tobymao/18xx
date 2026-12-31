# frozen_string_literal: true

require 'spec_helper'

# Frozen snapshot of the destination goal mechanism after a full fixture replay.
# Any deviation signals that a refactor step (Issue #12579) changed the behaviour,
# intentionally or not.
#
# Values captured at commit bc6657312. AVT and TBF reach their destination not via
# goal_reached!(:destination) but through the full-cap mechanism (game.rb ~line 589),
# hence goals=0.

describe Engine::Game::G18ESP::Game do
  describe '18ESP_game_end_second_eight' do
    # 1335 = total action count for this fixture; loads the complete game.
    let(:game) { fixture_at_action(1335) }

    it 'replays without exceptions' do
      expect(game.exception).to be_nil
    end

    it 'logs the destination goal exactly 8 times' do
      count = game.log.to_a.count { |e| e.message.include?('reached destination goal') }
      expect(count).to eq(8)
    end

    it 'logs each corporation reaching its destination goal at most once' do
      # Guards against double-emission from CDC (inter-OR) and Track (same-turn).
      # goal_reached! is idempotent, but a double log entry would still surface here.
      # Log format: "SFVA reached destination goal. ..." — split.first is the corp name.
      per_corp = game.log.to_a
        .select { |e| e.message.include?('reached destination goal') }
        .group_by { |e| e.message.split.first }
      per_corp.each do |corp, entries|
        expect(entries.size).to eq(1), "#{corp} logged 'reached destination goal' #{entries.size} times"
      end
    end

    it 'removes all destination icons by game end' do
      game.corporations.select(&:destination).each do |corp|
        icons = game.hex_by_id(corp.destination).tile.icons.map(&:name)
        expect(icons).not_to include(corp.name),
                             "#{corp.name}: destination icon still present on #{corp.destination}"
      end
    end

    # Frozen expected state per corporation at game end.
    # goals     = goals_reached_counter
    # connected = destination_connected?
    {
      'CRB' => { goals: 3, connected: true },
      'MCP' => { goals: 3, connected: true },
      'ZPB' => { goals: 3, connected: true },
      'FdSB' => { goals: 3, connected: true },
      'FdLR' => { goals: 2, connected: true },
      'SFVA' => { goals: 3, connected: true },
      'FdC' => { goals: 3, connected: true },
      'GSSR' => { goals: 3, connected: true },
      'AVT' => { goals: 0, connected: true },
      'TBF' => { goals: 0, connected: true },
    }.each do |sym, expected|
      it "#{sym} ends with goals_reached_counter=#{expected[:goals]} and destination_connected=#{expected[:connected]}" do
        corp = game.corporation_by_id(sym)
        expect(corp.goals_reached_counter).to eq(expected[:goals])
        expect(corp.destination_connected?).to eq(expected[:connected])
      end
    end

    describe 'connecting by an own tile lay' do
      it 'frees the token and pays the cash in the same turn' do
        game = fixture_at_action(103, clear_cache: true)
        fdsb = game.corporation_by_id('FdSB')
        cash = fdsb.cash
        data = JSON.parse(File.read("#{FIXTURES_DIR}/18ESP/18ESP_game_end_second_eight.json"))
        lay = data['actions'].find { |a| a['id'] == 104 }.except('auto_actions')

        expect(game.round.actions_for(fdsb)).not_to include('place_token')

        game.process_action(lay, add_auto_actions: true).maybe_raise!

        expect(fdsb.destination_connected?).to be(true)
        expect(fdsb.cash).to be > cash
        expect(game.round.actions_for(fdsb)).to include('place_token')
      end
    end
  end

  describe '18ESP_destination_token_release' do
    let(:data) { JSON.parse(File.read("#{FIXTURES_DIR}/18ESP/18ESP_destination_token_release.json")) }

    it "sees a connection over another corporation's track at the start of the next turn" do
      game = fixture_at_action(904, clear_cache: true)
      gssr = game.corporation_by_id('GSSR')
      pass = data['actions'].find { |a| a['id'] == 905 }.except('auto_actions')

      expect(gssr.destination_connected?).to be_falsy

      game.process_action(pass, add_auto_actions: true).maybe_raise!

      expect(game.round.current_entity).to eq(gssr)
      expect(gssr.destination_connected?).to be(true)
    end

    it 'loads without walking the map' do
      allow_any_instance_of(described_class).to receive(:check_for_destination_connection?).and_raise('walked the map')

      expect { Engine::Game.load(data).maybe_raise! }.not_to raise_error
    end
  end

  describe '18ESP_unreached_destination_phase_8' do
    describe 'destination connection walk' do
      let(:game) { fixture_at_action(600) }

      it 'agrees with the graph for every corporation still looking' do
        corps = game.corporations.select { |c| c.destination && !c.destination_connected? }
        expect(corps).not_to be_empty
        corps.each do |corp|
          graph = Engine::Graph.new(game, no_blocking: true)
          expected = graph.reachable_hexes(corp).include?(game.hex_by_id(corp.destination))
          expect(game.check_for_destination_connection?(corp)).to eq(expected), corp.id
        end
      end
    end
  end
end
