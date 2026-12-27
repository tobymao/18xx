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
    it 'passes when selling all available shares only raises L.29 to L.189 for a L.212 certificate' do
      expect(auto_pass_after(158).map(&:type)).to eq(['pass'])
    end

    it 'does not count the proceeds of selling RCS towards buying its double certificate' do
      expect(auto_pass_after(161).map(&:type)).to eq(['pass'])
    end

    it 'stops when selling 20% SFA raises L.29 to L.189 for a L.168 treasury certificate' do
      actions = auto_pass_after(164)
      expect(actions.map(&:type)).to eq(['program_disable'])
      expect(actions.first.reason).to include('sell shares', 'RCS', 'treasury')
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
    it 'stops when selling 20% AFG would pay for the ATA double certificate in the pool' do
      actions = auto_pass_after(381)
      expect(actions.map(&:type)).to eq(['program_disable'])
      expect(actions.first.reason).to include('sell shares', 'ATA', 'bank pool')
    end

    it 'stops when selling a share would free a certificate slot for IFT' do
      actions = auto_pass_after(465)
      expect(actions.map(&:type)).to eq(['program_disable'])
      expect(actions.first.reason).to include('sell shares', 'IFT', 'bank pool')
    end

    it 'passes when no double certificate is left for sale' do
      expect(auto_pass_after(468).map(&:type)).to eq(['pass'])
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
