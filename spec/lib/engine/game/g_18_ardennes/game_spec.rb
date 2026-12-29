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

    it 'names the cheapest concession when a player cannot afford any of theirs' do
      game = fixture_at_action(331)
      player = game.players.find { |p| p.name == 'Player 1' }
      concessions = player.companies.select { |c| c.type == :concession }
      expect(concessions.to_h { |c| [c.id, game.min_concession_cost(c)] }).to eq('BY' => 300, 'NL' => 280)

      concession = game.company_by_id('NL')
      expect(game.round.active_step.bankruptcy_description(player))
        .to include("needs at least #{game.format_currency(280)} to start #{concession.name} ")
    end
  end
end
