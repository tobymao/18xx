# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1849::Game do
  describe '1849_game_end_bank' do
    it 'offers the loan choice when the last operating corporation goes bankrupt' do
      game = fixture_at_action(201, clear_cache: true)
      sfa = game.corporation_by_id('SFA')
      (game.round.entities - [sfa]).each { |corporation| game.close_corporation(corporation) }
      player = sfa.owner

      game.process_action(Engine::Action::Bankrupt.new(sfa))

      expect(game.round).to be_a(Engine::Game::G1849::Round::Operating)
      expect(game.round.active_step).to be_a(Engine::Game::G1849::Step::LoanChoice)
      expect(game.round.active_entities).to eq([player])

      game.process_action(Engine::Action::Choose.new(player, choice: 'Take L.500 loan'))

      expect(game.round).to be_a(Engine::Round::Stock)
      expect(player.penalty).to eq(750)
    end
  end
end
