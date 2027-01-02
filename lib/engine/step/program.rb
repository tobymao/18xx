# frozen_string_literal: true

require_relative 'base'

module Engine
  module Step
    class Program < Base
      ACTIONS = %w[
        program_auction_bid
        program_buy_shares
        program_independent_mines
        program_merger_pass
        program_harzbahn_draft_pass
        program_share_pass
        program_close_pass
        program_run_and_pay
        program_disable
      ].freeze

      def actions(entity)
        return [] unless entity.player?

        ACTIONS
      end

      def process_program_auction_bid(action)
        process_program_enable(action)
      end

      def process_program_buy_shares(action)
        raise GameError, 'Until condition is unset' if !@game.loading && !action.until_condition

        action.goal_met_at_set = action.goal_met?(action.entity)
        process_program_enable(action)
      end

      def process_program_independent_mines(action)
        process_program_enable(action)
      end

      def process_program_merger_pass(action)
        process_program_enable(action)
      end

      def process_program_harzbahn_draft_pass(action)
        process_program_enable(action)
      end

      def process_program_share_pass(action)
        process_program_enable(action)
      end

      def process_program_close_pass(action)
        process_program_enable(action)
      end

      def process_program_run_and_pay(action)
        player = action.entity
        corporation = action.corporation
        raise GameError, "#{player.name} is not the president of #{corporation.name}" unless corporation.owner == player
        unless Action::ProgramRunAndPay::UNTIL_CONDITIONS.include?(action.until_condition)
          raise GameError, "Unknown until condition '#{action.until_condition}'"
        end

        mid_turn = @round.operating? && @round.current_operator == corporation && @round.current_operator_acted
        action.last_operated = mid_turn ? [@game.turn, @round.round_num] : corporation.last_operated
        action.trains = corporation.trains.dup

        remove_run_and_pay_program(player, corporation)
        @game.player_log(player, "Enabled programmed action '#{action}'")
        @game.programmed_actions[player] << action
      end

      def process_program_enable(action)
        remove_programmed_action(action.entity, action.type)
        @game.player_log(action.entity, "Enabled programmed action '#{action}'")
        @game.programmed_actions[action.entity] << action
        @round.player_enabled_program(action.entity) if @round.respond_to?(:player_enabled_program)
      end

      def process_program_disable(action)
        program = if action.corporation
                    remove_run_and_pay_program(action.entity, action.corporation)
                  else
                    remove_programmed_action(action.entity, action.original_type)
                  end
        return unless program

        reason = action.reason || 'unknown reason'
        @game.player_log(action.entity, "Disabled programmed action '#{program}' due to '#{reason}'")
      end

      def remove_programmed_action(entity, type)
        programs = @game.programmed_actions[entity].reject { |a| a.is_a?(Action::ProgramRunAndPay) }
        existing = if type && @game.class::ALLOW_MULTIPLE_PROGRAMS
                     programs.find { |a| a.type == type }
                   else
                     programs.last # delete last added
                   end
        @game.programmed_actions[entity].delete(existing) if existing
        existing
      end

      def remove_run_and_pay_program(entity, corporation)
        existing = @game.programmed_actions[entity].find do |a|
          a.is_a?(Action::ProgramRunAndPay) && a.corporation == corporation
        end
        @game.programmed_actions[entity].delete(existing) if existing
        existing
      end

      def skip!; end

      def blocks?
        false
      end
    end
  end
end
