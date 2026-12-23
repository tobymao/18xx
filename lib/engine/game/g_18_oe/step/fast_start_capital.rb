# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18OE
      module Step
        class FastStartCapital < Engine::Step::Base
          def actions(entity)
            entity == current_entity ? ['choose'] : []
          end

          def choice_is_amount?
            true
          end

          def choices
            [0, [limit, current_entity.owner.cash].min]
          end

          def choice_name
            "Extra cash for #{minor.name} (up to #{@game.format_currency(limit)})"
          end

          def description
            'Add Cash to Minors'
          end

          def process_choose(action)
            amount = action.choice.to_i
            max = choices.last
            raise GameError, "Amount must be between 0 and #{@game.format_currency(max)}" if amount.negative? || amount > max

            @game.add_fast_start_cash!(minor, amount)
            @round.next_entity_index!
            pass! if @round.entity_index.zero?
          end

          private

          def minor
            @game.corporation_by_id(current_entity.sym)
          end

          def limit
            @game.fast_start_extra_cash_limit(minor)
          end
        end
      end
    end
  end
end
