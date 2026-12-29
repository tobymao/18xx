# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1817::Game do
  describe '15528' do
    let(:data) { JSON.parse(File.read("#{FIXTURES_DIR}/1817/15528.json")) }

    it 'lets only the player who started the auction choose the home city' do
      game = fixture_at_action(85)
      action = Engine::Action::Base.action_from_h(data['actions'].find { |a| a['id'] == 86 }, game)

      expect(game.active_step).to be_a(Engine::Step::HomeToken)
      expect(game.active_players.map(&:id)).to eq([1594])
      expect(game.valid_actors(action).map(&:id)).to eq([1594])
    end
  end
end
