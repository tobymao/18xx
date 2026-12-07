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

  def owned_train(name)
    instance_double(Engine::Train, name: name)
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

  describe '#fills_train_limit_with_unrunnable_trains?' do
    def fills_limit?(variant)
      step.fills_train_limit_with_unrunnable_trains?(corporation, depot_train, variant)
    end

    it 'never blocks a train the corporation can run' do
      expect(fills_limit?(medium_variant)).to be(false)
    end

    context 'when the corporation already owns a runnable train' do
      let(:owned_trains) { [owned_train('3+3d'), owned_train('2a')] }

      it 'allows a train it cannot run in the last slot' do
        expect(fills_limit?(small_variant)).to be(false)
      end
    end

    context 'when two slots are free' do
      let(:owned_trains) { [owned_train('2a')] }

      it 'allows a train it cannot run' do
        expect(fills_limit?(small_variant)).to be(false)
      end
    end

    context 'when only one slot is free' do
      let(:owned_trains) { [owned_train('2a'), owned_train('2b')] }

      it 'blocks a train it cannot run' do
        expect(fills_limit?(small_variant)).to be(true)
      end
    end

    context 'when the purchase starts a phase with a lower train limit' do
      let(:owned_trains) { [owned_train('2a')] }
      let(:upcoming_phase) { { on: '4e', train_limit: { medium: 2 } } }

      it 'blocks a train it cannot run' do
        expect(fills_limit?(small_variant)).to be(true)
      end
    end
  end
end
