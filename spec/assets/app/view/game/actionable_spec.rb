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

  describe '#apply_server_action_timestamps' do
    let(:auto_action) { double('auto_action', created_at: 100) }
    let(:action) { double('action', id: 1, created_at: 100, auto_actions: [auto_action]) }
    let(:data_action) { { 'id' => 1, 'created_at' => 100, 'auto_actions' => [{ 'created_at' => 100 }] } }
    let(:raw_action) { { 'id' => 1, 'created_at' => 100, 'auto_actions' => [{ 'created_at' => 100 }] } }
    let(:game) { double('game', raw_actions: [raw_action]) }
    let(:saved) { { 'created_at' => 200, 'auto_actions' => [{ 'created_at' => 250 }] } }

    before do
      allow(action).to receive(:created_at=)
      allow(action).to receive(:clear_cache)
      allow(auto_action).to receive(:created_at=)
      host.instance_variable_set(:@game_data, { actions: [data_action] })
    end

    it 'takes the server time for the action, its auto actions, and the locally stored copies' do
      host.apply_server_action_timestamps(action, game, saved)

      expect(action).to have_received(:created_at=).with(200)
      expect(auto_action).to have_received(:created_at=).with(250)
      expect(action).to have_received(:clear_cache)
      expect(data_action['created_at']).to eq(200)
      expect(data_action['auto_actions'].first['created_at']).to eq(250)
      expect(raw_action['created_at']).to eq(200)
      expect(raw_action['auto_actions'].first['created_at']).to eq(250)
    end
  end
end
