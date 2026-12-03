# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18CZ::Step::BuyTrain do
  subject(:step) { described_class.allocate }

  let(:game) { Engine::Game::G18CZ::Game.allocate }
  let(:corporation) { instance_double(Engine::Corporation, type: :medium, trains: owned_trains) }
  let(:owned_trains) { [] }
  let(:depot_train) { instance_double(Engine::Train, sym: '4e') }
  let(:small_variant) { { name: '4e' } }
  let(:medium_variant) { { name: '3+3e' } }
  let(:upcoming_phase) { { on: '4e', train_limit: { medium: 3 } } }
  let(:current_phase) { { on: '3d', train_limit: { medium: 3 } } }

  before do
    step.instance_variable_set(:@game, game)
    allow(game).to receive(:phase).and_return(instance_double(Engine::Phase, upcoming: upcoming_phase,
                                                                              current: current_phase))
  end

  def owned_train(name, rusts_on: nil)
    instance_double(Engine::Train, name: name, rusts_on: rusts_on)
  end

  describe '#pass_if_cannot_buy_train?' do
    it 'does not pass while the corporation still must buy a runnable train' do
      allow(step).to receive(:must_buy_train?).with(corporation).and_return(true)

      expect(step.pass_if_cannot_buy_train?(corporation)).to be(false)
    end

    it 'passes once the corporation no longer must buy a train' do
      allow(step).to receive(:must_buy_train?).with(corporation).and_return(false)

      expect(step.pass_if_cannot_buy_train?(corporation)).to be(true)
    end
  end

  describe '#leaves_runnable_train?' do
    it 'always allows buying a train the corporation can run' do
      expect(step.leaves_runnable_train?(corporation, depot_train, medium_variant)).to be(true)
    end

    context 'when the corporation already owns a runnable train' do
      let(:owned_trains) { [owned_train('3+3d'), owned_train('2a'), owned_train('2b')] }

      it 'allows buying a train it cannot run' do
        expect(step.leaves_runnable_train?(corporation, depot_train, small_variant)).to be(true)
      end
    end

    context 'when two slots are free' do
      let(:owned_trains) { [owned_train('2a')] }

      it 'allows buying a train it cannot run' do
        expect(step.leaves_runnable_train?(corporation, depot_train, small_variant)).to be(true)
      end
    end

    context 'when only one slot is free' do
      let(:owned_trains) { [owned_train('2a'), owned_train('2b')] }

      it 'forbids buying a train it cannot run' do
        expect(step.leaves_runnable_train?(corporation, depot_train, small_variant)).to be(false)
      end
    end

    context 'when the purchase starts a phase with a lower train limit' do
      let(:owned_trains) { [owned_train('2a')] }
      let(:upcoming_phase) { { on: '4e', train_limit: { medium: 2 } } }

      it 'forbids buying a train it cannot run' do
        expect(step.leaves_runnable_train?(corporation, depot_train, small_variant)).to be(false)
      end
    end

    context 'when the purchase rusts the corporation\'s unrunnable trains' do
      let(:owned_trains) { [owned_train('2a', rusts_on: %w[4e]), owned_train('2b', rusts_on: %w[4e])] }

      it 'counts the freed slots' do
        expect(step.leaves_runnable_train?(corporation, depot_train, small_variant)).to be(true)
      end
    end
  end
end
