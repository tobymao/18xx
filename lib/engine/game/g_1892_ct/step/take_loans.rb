# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1892CT
      module Step
        class TakeLoans < Engine::Step::Base
          def setup
            @consecutive_passes = 0
          end

          def description
            'Take Loans'
          end

          def pass_description
            'Pass (Loans)'
          end

          def actions(entity)
            return [] unless entity == current_entity
            return %w[pass] unless @game.max_loans_per_turn(entity).positive?

            %w[choose pass]
          end

          def choice_name
            'Take loans'
          end

          def choices
            counts = (1..@game.max_loans_per_turn(current_entity)).to_a
            counts.to_h { |count| [count.to_s, "#{count} Loan#{count == 1 ? '' : 's'}"] }
          end

          def choice_explanation
            return if priority_deal_moving? || current_entity != @round.entities.first

            ['Warning: you hold the Priority Deal. Taking a loan starts moving it, as in a Stock Round, to the left of '\
             'the last player to take a loan.']
          end

          def visible_corporations
            @game.stock_round_corporations
          end

          def visible_companies
            @game.buyable_bank_owned_companies
          end

          def show_players_and_bank?
            true
          end

          def priority_deal_moving?
            !!@round.last_to_act
          end

          def process_choose(action)
            player = action.entity
            count = action.choice.to_i
            raise GameError, "#{player.name} cannot take #{action.choice} loans" unless choices.include?(count.to_s)

            @game.take_loans!(player, count)
            @round.last_to_act = player if priority_deal_moving? || player == @round.entities.first
            @consecutive_passes = 0
            @round.next_entity_index!
          end

          def process_pass(action)
            log_pass(action.entity)
            @consecutive_passes += 1
            @round.next_entity_index!
            pass! if @consecutive_passes == @round.entities.size
          end
        end
      end
    end
  end
end
