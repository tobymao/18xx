# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1862::Game do
  describe '1862_game_end_bank' do
    let(:corporation_id) { 'ECR' }

    context 'when a new corporation must upgrade its home hex to place its marker' do
      it 'offers the merge option before the home upgrade' do
        game = fixture_at_action(589)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.current_entity).to eq(corporation)
        expect(game.round.upgrade_before_token).to include(corporation)
        expect(game.round.active_step).to be_a(Engine::Game::G1862::Step::Merge)
        expect(game.round.actions_for(corporation)).to include('merge', 'pass')
        expect(game.round.actions_for(corporation)).not_to include('lay_tile')
      end

      it 'treats the marker as connected to the track on its home hex' do
        game = fixture_at_action(589)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.round.active_step.mergeable(corporation).map(&:id)).to eq(['E&H'])
      end

      it 'offers the home upgrade after the merge option is declined' do
        game = fixture_at_action(594)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.round.active_step).to be_a(Engine::Game::G1862::Step::HomeUpgrade)
        expect(game.round.actions_for(corporation)).to include('lay_tile')
        expect(game.round.actions_for(corporation)).not_to include('merge')
        expect(corporation.tokens.first.used).to be(false)
      end
    end
  end
end
