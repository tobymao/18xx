# frozen_string_literal: true

require 'spec_helper'
require 'view/game/actionable'

describe View::Game::Actionable do
  let(:host_class) do
    Class.new(Snabberb::Component) do
      include View::Game::Actionable

      attr_reader :stored, :processed

      def initialize(*args)
        super(*args)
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
end
