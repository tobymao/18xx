# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1848::Step::BlockingLoan do
  let(:game) { Engine::Game::G1848::Game.new(%w[a b c]) }
  let(:corporation) { game.corporation_by_id('SAR') }
  let(:round) { double('round', loan_taken: false) }
  let(:step) { described_class.new(game, round) }
  let(:in_first_column) { true }

  before do
    allow(step).to receive(:current_entity).and_return(corporation)
    allow(game).to receive(:can_take_loan?).with(corporation).and_return(true)
    allow(game).to receive(:first_column?).with(corporation).and_return(in_first_column)
  end

  it 'lets a trainless corporation one step from receivership take a loan or pass' do
    expect(step.actions(corporation)).to eq(%w[take_loan pass])
  end

  it 'offers nothing to a corporation that owns a train' do
    allow(corporation).to receive(:trains).and_return([double('train')])

    expect(step.actions(corporation)).to eq([])
  end

  context 'when the corporation is not one step from receivership' do
    let(:in_first_column) { false }

    it 'offers nothing' do
      expect(step.actions(corporation)).to eq([])
    end
  end

  it 'becomes inactive once the corporation passes' do
    step.process_pass(Engine::Action::Pass.new(corporation))

    expect(step).not_to be_active
  end
end
