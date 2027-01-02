# frozen_string_literal: true

require_relative '../action/pass'
require_relative '../action/program_disable'

module Engine
  module Step
    module ProgrammerRunAndPay
      def activate_program_run_and_pay(entity, program)
        return if @game.finished
        return unless program.corporation == entity
        return if enabled_after_operating?(program)

        reason = run_and_pay_disable_reason(entity, program)
        return [disable_run_and_pay(program, reason)] if reason

        run_and_pay_actions(entity, program)
      end

      def enabled_after_operating?(program)
        program.last_operated == [@game.turn, @round.round_num]
      end

      def run_and_pay_actions(entity, _program)
        [Action::Pass.new(entity)] if @round.step_for(entity, 'pass') == self
      end

      def run_and_pay_disable_reason(entity, program)
        return 'phase change' if program.phase_ended?(@game)

        trains = entity.last_run_trains
        return 'there is no previous run' if trains.empty?

        return 'a train from the previous run is gone' unless (trains - entity.trains).empty?

        "#{entity.name} has a new train" unless (entity.trains - program.trains).empty?
      end

      def disable_run_and_pay(program, reason)
        Action::ProgramDisable.new(
          program.entity,
          reason: reason,
          original_type: program.type,
          corporation: program.corporation,
        )
      end
    end
  end
end
