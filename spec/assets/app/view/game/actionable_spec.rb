# frozen_string_literal: true

require 'spec_helper'
require 'view/game/actionable'

describe View::Game::Actionable do
  let(:host_class) do
    Class.new(Snabberb::Component) do
      include View::Game::Actionable

      attr_reader :stored, :processed

      def initialize(*args)
        super
        @processed = []
      end

      def store(key, value, skip: false)
        @stored = [key, value, skip]
      end

      def process_action(action)
        @processed << action
      end
    end
  end
  let(:host) { host_class.new(nil, game: nil) }
  let(:player) { instance_double(Engine::Player, name: 'Alice') }
  let(:entity) { double('entity', player: player) }
  let(:consenter) { instance_double(Engine::Player, name: 'Bob') }
  let(:clicked) { [] }
  let(:click) { -> { clicked << true } }

  def confirm_opts
    host.stored[1]
  end

  it 'keeps the plain consent text without a deal' do
    host.check_consent(entity, consenter, click)
    confirm_opts[:click].call

    expect(confirm_opts[:message]).to eq('Click confirm if Bob has already consented to this action.')
    expect(host.processed.first.message).to eq('• confirmed receiving consent from Bob')
    expect(clicked).to eq([true])
  end

  it 'names the deal in the prompt and the log' do
    host.check_consent(entity, consenter, click, deal: 'merging B into LNWR')
    confirm_opts[:click].call

    expect(confirm_opts[:message]).to eq('Click confirm if Bob has already consented to merging B into LNWR.')
    expect(host.processed.first.message).to eq('• confirmed receiving consent from Bob to merging B into LNWR')
  end

  describe '#apply_saved_action_timestamps!' do
    def setup_action
      data = JSON.parse(File.read("#{FIXTURES_DIR}/1846/222264.json"))
      game = Engine::Game.load(data, at_action: 27)
      action_hash = data['actions'].find { |action| action['id'] == 28 }
      action = Engine::Action::Base.action_from_h(action_hash.except('auto_actions'), game)
      game.process_action(action, add_auto_actions: true).maybe_raise!
      [game, action]
    end

    it 'takes the saved times for the action, its auto actions, and their shared hashes' do
      game, action = setup_action
      data_action = action.to_h
      auto_action = action.auto_actions.first
      host.instance_variable_set(:@game_data, { actions: [data_action] })
      expect(data_action).to equal(game.raw_actions.last)
      expect(data_action['auto_actions'].first).to equal(auto_action.to_h)
      saved = {
        'created_at' => 200,
        'auto_actions' => action.auto_actions.map { { 'created_at' => 250 } },
      }

      host.apply_saved_action_timestamps!(action, saved)

      expect(action.created_at).to eq(200)
      expect(data_action['created_at']).to eq(200)
      expect(game.raw_actions.last['created_at']).to eq(200)
      expect(auto_action.created_at).to eq(250)
      expect(data_action['auto_actions'].first['created_at']).to eq(250)
      expect(auto_action.to_h['created_at']).to eq(250)
    end
  end

  describe 'a delayed action response' do
    let(:host_class) do
      Class.new(Snabberb::Component) do
        include View::Game::Actionable

        attr_reader :store_data

        def initialize(*args)
          super
          @store_data = { 'connection' => @connection, 'game_data' => @game_data }
        end

        def store(key = nil, value = nil, skip: false)
          return @store_data if key.nil?

          @store_data[key.to_s] = value
          instance_variable_set("@#{key}", value)
        end

        def participant?
          true
        end

        def valid_actor?(_action)
          true
        end

        def hotseat?
          false
        end
      end
    end
    let(:pending) { [] }
    let(:connection) do
      pending_requests = pending
      Struct.new(:unsaved_actions).new([]).tap do |conn|
        conn.define_singleton_method(:post) do |_url, json, &block|
          pending_requests << [json, block]
        end
      end
    end
    let(:game) { Engine::Game::G1889::Game.new({ 1 => 'a', 2 => 'b' }, id: 1, seed: 1) }
    let(:game_data) { { actions: [], settings: {}, user: { id: 1 } }.merge('id' => 1) }
    let(:host) { host_class.new(nil, game: game, game_data: game_data, connection: connection, user: { 'id' => 1 }) }

    before do
      stub_const('Lib::Params', Class.new { def self.[](_) = nil })
      stub_const('Lib::Storage', Class.new { def self.[](_) = nil })
      stub_const('GameManager', Module.new { def self.url(*) = '/game/1/action' })
    end

    def respond(index)
      json, callback = pending[index]
      callback.call('action' => json.merge('created_at' => 5))
    end

    it 'keeps an undone move undone when the response to the move arrives late' do
      host.process_action(Engine::Action::Pass.new(game.current_entity))
      host.process_action(Engine::Action::Undo.new(game.current_entity))
      undone_game = host.store_data['game']
      expect(undone_game).not_to equal(game)

      respond(0)

      expect(host.store_data['game']).to equal(undone_game)
      expect(host.store_data['game'].actions).to be_empty
    end

    %i[in_order reversed].each do |order|
      it "keeps the undone game when the responses arrive #{order}" do
        host.process_action(Engine::Action::Pass.new(game.current_entity))
        host.process_action(Engine::Action::Undo.new(game.current_entity))
        undone_game = host.store_data['game']

        (order == :in_order ? [0, 1] : [1, 0]).each { |index| respond(index) }

        expect(host.store_data['game']).to equal(undone_game)
        expect(host.store_data['game'].actions).to be_empty
      end
    end

    it 'fetches the game again when the server saved the move under another id' do
      entity = game.current_entity
      server_actions = [
        { 'type' => 'message', 'entity' => 2, 'entity_type' => 'player', 'message' => 'hi', 'id' => 1 },
        { 'type' => 'pass', 'entity' => entity.id, 'entity_type' => 'player', 'id' => 2, 'user' => 1 },
      ]
      connection.define_singleton_method(:get) { |_url, &block| block.call('id' => 1, 'actions' => server_actions) }
      host.process_action(Engine::Action::Pass.new(entity))
      json, callback = pending.first

      callback.call('action' => json.merge('id' => 2, 'created_at' => 5))

      expect(host.store_data['game'].raw_actions.map { |a| a['id'] }).to eq([1, 2])
    end

    it 'keeps a move the fetched game does not have yet' do
      fetched = []
      connection.define_singleton_method(:get) { |_url, &block| fetched << block }
      2.times { host.process_action(Engine::Action::Pass.new(game.current_entity)) }
      json, callback = pending.first
      callback.call('action' => json.merge('id' => 2, 'created_at' => 5))

      message = { 'type' => 'message', 'entity' => 2, 'entity_type' => 'player', 'message' => 'hi', 'id' => 1, 'user' => 2 }
      fetched.first.call('id' => 1, 'actions' => [message, json.merge('id' => 2)])

      expect(host.store_data['game'].raw_actions.map { |a| a['type'] }).to eq(%w[pass pass])
    end

    it 'does not fetch the game when the server saved the move under the sent id' do
      expect(connection).not_to receive(:get)
      host.process_action(Engine::Action::Pass.new(game.current_entity))

      respond(0)
    end

    it 'sends every move at once with the moves it follows that are not saved yet' do
      3.times { host.process_action(Engine::Action::Pass.new(game.current_entity)) }
      respond(0)
      host.process_action(Engine::Action::Undo.new(game.current_entity))

      follows = pending.map { |json, _| [json['id'], json['last_saved_id'], json['unsaved_actions'].map { |a| a['id'] }] }
      expect(follows).to eq([[1, 0, []], [2, 0, [1]], [3, 0, [1, 2]], [4, 1, [2, 3]]])
    end

    it 'leaves a game replaced by another player\'s undo alone' do
      host.process_action(Engine::Action::Pass.new(game.current_entity))
      replacement = game.clone(game.raw_actions)
      host.store(:game, replacement, skip: true)

      respond(0)

      expect(host.store_data['game']).to equal(replacement)
    end
  end
end
