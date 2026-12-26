# frozen_string_literal: true

require 'spec_helper'

# fixture_at_action derives the game title from the outermost describe class (.title),
# so this spec must be rooted at the Game class rather than the Step class.
describe Engine::Game::G18India::Game do
  # WR has laid its tile and its owner holds P3 (an upgrade it can still reach), but WR has no
  # token to place, so the Token step would otherwise be skipped before P3 could be used (GH #11362).
  describe '18India_game_end_bank' do
    describe Engine::Game::G18India::Step::Track do
      let(:game) { fixture_at_action(616, clear_cache: true) }
      let(:wr) { game.corporation_by_id('WR') }
      let(:p3) { game.company_by_id('P3') }
      let(:step) { game.round.active_step }

      it 'stays blocking with only pass while P3 can still be used' do
        expect(step).to be_a(described_class)
        expect(step.actions(wr)).to eq(%w[pass])
      end

      it 'leaves P3 available through the special track step' do
        special = game.round.steps.find { |s| s.is_a?(Engine::Step::SpecialTrack) }

        expect(special.actions(p3)).to include('lay_tile')
      end

      it 'moves on once the player passes' do
        game.process_action(Engine::Action::Pass.new(wr))

        expect(game.exception).to be_nil
        expect(game.round.active_step).not_to be_a(described_class)
      end

      it 'does not block when no P2/P3 is held' do
        track = step
        p3.owner.companies.delete(p3)

        expect(track.actions(wr)).to eq([])
      end
    end

    describe Engine::Game::G18India::Step::Track, 'with an unreachable P2/P3 target' do
      let(:game) { fixture_at_action(421, clear_cache: true) }
      let(:eir) { game.corporation_by_id('EIR') }

      it 'does not stay blocking for a hex the ability cannot reach' do
        track = game.round.steps.find { |s| s.is_a?(described_class) }

        expect(track.actions(eir)).to eq([])
      end
    end
  end
end
