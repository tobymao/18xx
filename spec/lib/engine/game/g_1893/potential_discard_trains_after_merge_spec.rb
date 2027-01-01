# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1893::Game do
  describe '1893_game_end_bank' do
    it 'does not offer a pass while over the train limit' do
      game = fixture_at_action(112, clear_cache: true)
      step = game.round.active_step
      corporation = step.crowded_corps.first
      allow(game).to receive(:train_limit).with(corporation).and_return(0)

      expect(step.actions(corporation)).to eq(%w[discard_train])
    end
  end
end
