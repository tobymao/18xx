# frozen_string_literal: true

require './spec/spec_helper'
require 'json'

module Engine
  describe Action::ProgramRunAndPay do
    let(:data) { JSON.parse(File.read('spec/fixtures/1830/26855.json')) }
    let(:game) { Game.load(data, at_action: 210) }
    let(:corporation) { game.corporation_by_id('PRR') }
    let(:president) { corporation.owner }
    let(:programs) { game.programmed_actions[president] }

    def program(until_condition: 'end', phase: game.phase.name, target: corporation)
      Action::ProgramRunAndPay.new(president, corporation: target, until_condition: until_condition, phase: phase,
                                              last_operated: target.last_operated)
    end

    def enable(**program_args)
      game.process_action(program(**program_args), add_auto_actions: true)
    end

    def auto_action_types
      game.raw_actions.last['auto_actions'].map { |a| a['type'] }
    end

    it 'skips track and token, repeats the previous run, pays out and skips buying trains' do
      expect(game.current_entity).to eq(corporation)

      enable

      expect(auto_action_types).to eq(%w[pass pass run_routes dividend pass pass])
      expect(game.log.to_a.map(&:message)).to include('PRR runs a 3 train for $30: H12-H10',
                                                      'PRR runs a 3 train for $30: H16-H12')
      expect(corporation.operating_history.values.last.dividend_kind).to eq('payout')
      expect(programs.map(&:corporation)).to eq([corporation])
    end

    it 'replays the auto actions it generated' do
      enable
      replayed = Game.load(data.merge('actions' => game.raw_actions), strict: true)

      expect(replayed.exception).to be_nil
      expect(replayed.programmed_actions[replayed.player_by_id(president.id)].size).to eq(1)
    end

    it 'disables itself once the phase it was enabled in has ended' do
      enable(until_condition: 'phase', phase: '3')

      expect(auto_action_types).to eq(%w[program_disable])
      expect(programs).to be_empty
      expect(game.current_entity).to eq(corporation)
    end

    it 'runs the whole next operating turn once, then is dropped at the round change' do
      enable(until_condition: 'turn')

      expect(auto_action_types).to eq(%w[pass pass run_routes dividend pass pass])
      expect(programs.first.disable?(game)).to be(true)
    end

    it 'is kept until the corporation has operated' do
      expect(program(until_condition: 'turn').disable?(game)).to be(false)
    end

    it 'disables itself when the previous run is no longer valid' do
      game
      allow_any_instance_of(Route).to receive(:revenue).and_raise(GameError, 'blocked')

      enable

      expect(auto_action_types).to eq(%w[pass pass program_disable])
      expect(game.round.active_step).to be_a(Step::Route)
    end

    it 'disables itself when a train from the previous run is gone' do
      game.rust(corporation.trains.first)

      enable

      expect(auto_action_types).to eq(%w[program_disable])
      expect(programs).to be_empty
    end

    context 'when enabled after the corporation has already run this round' do
      let(:game) { Game.load(data, at_action: 218) }

      it 'waits for the next operating turn instead of skipping the train purchase' do
        expect(game.current_entity).to eq(corporation)
        expect(game.round.active_step).to be_a(Step::BuyTrain)

        enable(until_condition: 'turn')

        expect(game.raw_actions.last['auto_actions']).to be_nil
        expect(game.round.active_step).to be_a(Step::BuyTrain)
        expect(programs.size).to eq(1)
      end
    end

    it 'does nothing once the game has ended' do
      game.process_action(program)
      allow(game).to receive(:finished).and_return(true)

      expect(game.round.auto_actions.to_a).to be_empty
    end

    it 'is only offered by titles that allow it' do
      expect(game.available_programmed_actions).to include(described_class)
      expect(Game::G1862::Game.new(%w[a b c]).available_programmed_actions).not_to include(described_class)
    end

    it 'can only be enabled by the president' do
      other = game.corporations.find { |c| game.players.include?(c.owner) && c.owner != president }
      enable(target: other)

      expect(game.exception.message).to eq("#{president.name} is not the president of #{other.name}")
    end

    it 'is kept when another programmed action is enabled or disabled' do
      game.process_action(program)
      game.process_action(Action::ProgramSharePass.new(president))
      game.process_action(Action::ProgramDisable.new(president, reason: 'user', original_type: 'program_share_pass'))

      expect(programs.map(&:type)).to eq(%w[program_run_and_pay])
    end

    it 'is removed by a disable for its corporation' do
      game.process_action(program)
      game.process_action(Action::ProgramDisable.new(president, reason: 'user', original_type: 'program_run_and_pay',
                                                                corporation: corporation))

      expect(programs).to be_empty
    end

    describe 'last run trains' do
      it 'lists the trains that ran in the last operating turn' do
        expect(corporation.last_run_trains.map(&:id)).to eq(%w[3-2 3-3])
      end

      it 'leaves out a train bought after the last run' do
        b_and_o = game.corporation_by_id('B&O')

        expect(b_and_o.last_run_trains.map(&:id)).to eq(%w[3-4])
        expect((b_and_o.trains - b_and_o.last_run_trains).map(&:id)).to eq(%w[4-0])
      end
    end

    describe '#disable?' do
      it 'keeps the program until the end of the game' do
        expect(program(until_condition: 'end', phase: '2').disable?(game)).to be(false)
      end

      it 'drops the program once the player loses the presidency' do
        enabled = program
        corporation.owner = game.players.find { |player| player != president }

        expect(enabled.disable?(game)).to be(true)
      end

      it 'drops the program once the phase changes' do
        expect(program(until_condition: 'phase', phase: '3').disable?(game)).to be(true)
      end
    end
  end
end
