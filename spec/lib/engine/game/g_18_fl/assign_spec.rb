# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18FL::Game do
  describe 'POSC_port_token_assign' do
    let(:game) { fixture_at_action(20) }
    let(:posc) { game.company_by_id('POSC') }
    let(:sr) { game.corporation_by_id('SR') }
    let(:step) { game.round.steps.find { |s| s.is_a?(Engine::Game::G18FL::Step::Assign) } }

    it 'replays the old assign_corporation action while loading' do
      allow(game).to receive(:loading).and_return(true)

      step.process_assign(Engine::Action::Assign.new(posc, target: sr))

      expect(sr.assigned?(posc.id)).to be true
      expect(posc.closed?).to be true
    end

    it 'does not allow assigning POSC to a corporation in a new action' do
      expect do
        step.process_assign(Engine::Action::Assign.new(posc, target: sr))
      end.to raise_error(Engine::GameError)
    end
  end
end
