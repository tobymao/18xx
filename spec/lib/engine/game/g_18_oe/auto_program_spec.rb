# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE auto programs and stock round choices' do
  include G18OESpecHelpers

  let(:game) { new_game(%w[a b c d]) }
  let(:turn) { 1 }
  let(:round) { stock_round!(game, turn: turn) }
  let(:actor) { round.current_entity }

  def choose!(player, choice, target = nil)
    act!(game, Engine::Action::Choose.new(player, choice: choice, target: target))
  end

  def pass!(player)
    pass = Engine::Action::Pass.new(player)
    game.process_action(pass, add_auto_actions: true)
    raise "#{pass.class}: #{game.exception}" if game.exception

    pass
  end

  context 'after the first stock round' do
    let(:turn) { 2 }

    it 'stops the other players\' programs on their next turn when BBBT re-sets a par value' do
      allow(game).to receive(:major_phase?).and_return(true)
      bbbt = give_company!(actor, game.company_by_id('BBBT'))
      regional = start_regional!(game, 'LNWR', actor)
      major = start_major!(game, 'PLM', actor)
      act!(game, Engine::Action::ProgramBuyShares.new(game.players[1], corporation: major, until_condition: 2))
      act!(game, Engine::Action::ProgramSharePass.new(game.players[2]))
      act!(game, Engine::Action::ProgramSharePass.new(actor))

      choose!(actor, 'bbbt_repar', bbbt)
      choose!(actor, 'repar_75', regional)

      [1, 2].each do |index|
        pass = pass!(round.current_entity)
        expect(pass.auto_actions.map(&:class)).to eq([Engine::Action::ProgramDisable])
        expect(pass.auto_actions.first.reason).to eq('Unknown action choose disabling for safety')
        expect(game.programmed_actions[game.players[index]]).to be_empty
      end
      expect(game.programmed_actions[actor].size).to eq(1)
    end
  end

  it 'leaves the other players\' programs on when a share is reserved' do
    regional = start_regional!(game, 'LNWR', actor)
    responder = game.players[1]
    act!(game, Engine::Action::ProgramSharePass.new(responder))

    choose!(actor, 'reserve', regional)

    pass = pass!(actor)
    expect(pass.auto_actions.map { |action| [action.class, action.entity] })
      .to eq([[Engine::Action::Pass, responder]])
    expect(game.programmed_actions[responder].size).to eq(1)
  end
end
