# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Ardennes::Game do
  describe '18Ardennes_game_end_bank' do
    def emergency_train_actions(action)
      game = fixture_at_action(action)
      game.round.active_step.actions(game.current_entity)
    end

    it 'lets a president who owns a minor sell it to buy a train' do
      expect(emergency_train_actions(409)).to eq(%w[sell_shares buy_train sell_company])
    end

    it 'does not offer to sell a minor when the president owns none' do
      expect(emergency_train_actions(403)).to eq(%w[sell_shares buy_train])
    end
  end
end
