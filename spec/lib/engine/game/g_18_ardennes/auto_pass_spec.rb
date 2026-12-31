# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Ardennes::Game do
  describe '18Ardennes_game_end_bank' do
    it 'keeps auto-pass enabled when another player buys the Guillaume-Luxembourg' do
      game = fixture_at_action(525, clear_cache: true)
      buyer = game.current_entity
      passing_player = game.round.entities[(game.round.entity_index + 1) % game.round.entities.size]
      gl = game.company_by_id('GL')

      gl.owner.companies.delete(gl)
      gl.owner = game.bank
      game.process_action(Engine::Action::ProgramSharePass.new(passing_player)).maybe_raise!

      buy = Engine::Action::BuyCompany.new(buyer, company: gl, price: 100)
      game.process_action(buy, add_auto_actions: true).maybe_raise!

      expect(buy.auto_actions.map(&:type)).to eq(['pass'])
      expect(buy.auto_actions.first.entity).to eq(passing_player)
    end
  end
end
