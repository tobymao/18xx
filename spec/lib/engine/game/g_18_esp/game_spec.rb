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
  it 'logs a bid before the players who drop out and the win' do
    game = described_class.new(%w[a b c])
    first, second = game.players
    company = game.round.active_step.available.first
    game.process_action(Engine::Action::Bid.new(first, company: company, price: company.min_bid)).maybe_raise!
    game.process_action(Engine::Action::Bid.new(second, company: company, price: second.cash)).maybe_raise!

    messages = game.log.map(&:message)
    expect(messages[messages.index('b bids ₧860 for La Habana - Güines'), 4]).to eq(
      [
        'b bids ₧860 for La Habana - Güines',
        'a cannot bid ₧865 and is out of the auction for La Habana - Güines',
        'c cannot bid ₧865 and is out of the auction for La Habana - Güines',
        'b wins the auction for La Habana - Güines with a bid of ₧860',
      ]
    )
  end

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
  end

  describe 'destination connection' do
    def play_live(fixture, action_id)
      data = JSON.parse(File.read("#{FIXTURES_DIR}/18ESP/#{fixture}.json"))
      action = data['actions'].find { |a| a['id'] == action_id }.except('auto_actions')
      game = Engine::Game.load(data, at_action: action_id - 1)
      game.process_action(action, add_auto_actions: true).maybe_raise!
    end

    it "connects through cities full of other corporations' tokens" do
      game = play_live('18ESP_destination_token_release', 719)
      mza = game.corporation_by_id('MZA')

      expect(game.graph.reachable_hexes(mza)).not_to include(game.hex_by_id(mza.destination))
      expect(mza.destination_connected?).to be(true)
    end

    it 'does not connect a corporation without track to its destination' do
      game = play_live('18ESP_game_end_second_eight', 96)

      expect(game.round.current_entity.id).to eq('SFVA')
      expect(game.corporation_by_id('SFVA').destination_connected?).to be_falsy
    end

    it 'frees the token in the turn the corporation connects' do
      game = play_live('18ESP_game_end_second_eight', 104)
      fdsb = game.corporation_by_id('FdSB')

      expect(fdsb.destination_connected?).to be(true)
      expect(game.round.actions_for(fdsb)).to include('place_token')
    end

    it 'rejects a connection sent for a corporation that is not connected' do
      data = JSON.parse(File.read("#{FIXTURES_DIR}/18ESP/18ESP_game_end_second_eight.json"))
      game = Engine::Game.load(data, at_action: 96)
      sfva = game.corporation_by_id('SFVA')
      connection = Engine::Action::DestinationConnection.new(sfva, corporations: [sfva])

      expect { game.process_action(connection).maybe_raise! }.to raise_error(Engine::GameError, /not connected/)
      expect(sfva.cash).to eq(350)
    end

    it 'loads without walking the map' do
      expect_any_instance_of(described_class).not_to receive(:check_for_destination_connection?)

      data = JSON.parse(File.read("#{FIXTURES_DIR}/18ESP/18ESP_destination_token_release.json"))
      Engine::Game.load(data).maybe_raise!
    end
  end
end
