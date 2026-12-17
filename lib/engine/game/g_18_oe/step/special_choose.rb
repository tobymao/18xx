# frozen_string_literal: true

require_relative '../../../step/special_choose'
require_relative 'skip_abbreviated_round'

module Engine
  module Game
    module G18OE
      module Step
        class SpecialChoose < Engine::Step::SpecialChoose
          include SkipAbbreviatedRound

          def actions(entity)
            return [] if entity&.company? && entity == @game.bbbt_private && choices_ability(entity).empty?

            super
          end

          def choices_ability(company)
            return bbbt_choices if company == @game.bbbt_private

            super
          end

          def process_choose_ability(action)
            return start_bbbt(action) if action.entity == @game.bbbt_private

            @game.acquire_swift_metropolitan_train!(@round.current_operator)
            ability = @game.abilities(action.entity, :choose_ability)
            action.entity.remove_ability(ability) if ability
          end

          private

          def bbbt_choices
            owner = @game.bbbt_owner
            return {} unless owner
            return {} unless @game.reparrable_corporations(owner).any?

            { 'use' => 'Re-set a par value' }
          end

          def start_bbbt(action)
            raise GameError, 'Cannot use the private' unless action.choice == 'use'

            bbbt_step.start!(@game.bbbt_owner, :repar)
          end

          def bbbt_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::BBBTAbility) }
          end
        end
      end
    end
  end
end
