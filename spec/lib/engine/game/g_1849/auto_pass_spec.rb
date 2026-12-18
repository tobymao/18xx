# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1849::Game do
  def auto_pass_after(action_id)
    game = fixture_at_action(action_id, clear_cache: true)
    program = Engine::Action::ProgramSharePass.new(game.current_entity)
    game.process_action(program, add_auto_actions: true).maybe_raise!
    program.auto_actions
  end

  describe '1849_game_end_bank' do
    it 'passes with L.29 when the last treasury certificate costs L.212' do
      expect(auto_pass_after(158).map(&:type)).to eq(['pass'])
    end

    { 'treasury' => [215, 'RCS'], 'bank pool' => [293, 'ATA'] }.each do |source, (action_id, corporation)|
      it "stops for a purchasable 20% certificate in the #{source}" do
        actions = auto_pass_after(action_id)
        expect(actions.map(&:type)).to eq(['program_disable'])
        expect(actions.first.reason).to include(corporation, source)
      end
    end
  end

  describe 27_939 do
    it 'passes when the pool certificate is unaffordable and the player cannot block it' do
      expect(auto_pass_after(381).map(&:type)).to eq(['pass'])
    end

    it 'passes after selling the last share of a company with its double certificate in the pool' do
      expect(auto_pass_after(193).map(&:type)).to eq(['pass'])
    end

    it 'still offers a player who already sold IFT the chance to block its double certificate' do
      actions = auto_pass_after(391)
      expect(actions.map(&:type)).to eq(['program_disable'])
      expect(actions.first.reason).to include('sell IFT', 'bank pool')
    end
  end
end
