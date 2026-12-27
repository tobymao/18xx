# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1849::Game do
    context '1849_game_end_bank' do
      it 'auto-passes after the program purchase meets the goal on an earlier turn' do
        game = fixture_at_action(28, clear_cache: true)
        player = game.current_entity
        corp = game.corporation_by_id('ATA')
        program = Action::ProgramBuyShares.new(
          player,
          corporation: corp,
          until_condition: 1,
          from_market: false,
          auto_pass_after: true
        )
        game.process_action(program, add_auto_actions: true).maybe_raise!

        expect(program.auto_actions.map(&:type)).to eq(['buy_shares'])
        expect(player.num_shares_of(corp)).to eq(1)
        expect(game.programmed_actions[player]).to eq([program])

        trigger = nil
        10.times do
          action = Action::Pass.new(game.current_entity)
          game.process_action(action, add_auto_actions: true).maybe_raise!
          if action.auto_actions.any? { |a| a.entity == player }
            trigger = action
            break
          end
        end
        expect(trigger).not_to be_nil
        target_actions = trigger.auto_actions.select { |a| a.entity == player }
        expect(target_actions.map(&:type)).to eq(%w[program_disable program_share_pass pass])
        expect(target_actions.first.reason).to eq('1 share(s) bought in ATA, end condition met')
      end
    end
  end
end
