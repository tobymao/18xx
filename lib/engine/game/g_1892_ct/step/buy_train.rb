# frozen_string_literal: true

require_relative '../../../step/buy_train'

module Engine
  module Game
    module G1892CT
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          def actions(entity)
            actions = super
            return actions unless can_take_emergency_loan?(entity)

            actions + ['choose']
          end

          def choice_name
            'Emergency loan'
          end

          def choices
            { 'loan' => "Take a loan (#{@game.format_currency(@game.loan_value)})" }
          end

          def process_choose(action)
            corporation = action.entity
            president = corporation.owner
            raise GameError, "#{president.name} cannot take a loan" unless can_take_emergency_loan?(corporation)

            @game.take_loans!(president, 1)
          end

          def must_take_player_loan?(corporation)
            return false unless can_take_emergency_loan?(corporation)

            @game.liquidity(corporation.owner, emergency: true) + corporation.cash < needed_cash(corporation)
          end

          def can_take_emergency_loan?(corporation)
            return false unless corporation == current_entity
            return false unless must_buy_train?(corporation)

            president = corporation.owner
            president&.player? &&
              @game.can_take_emergency_loan?(president) &&
              available_cash(president) < needed_cash(corporation)
          end
        end
      end
    end
  end
end
