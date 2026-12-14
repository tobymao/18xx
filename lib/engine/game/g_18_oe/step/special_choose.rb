# frozen_string_literal: true

require_relative '../../../step/special_choose'
require_relative 'skip_abbreviated_round'

module Engine
  module Game
    module G18OE
      module Step
        class SpecialChoose < Engine::Step::SpecialChoose
          include SkipAbbreviatedRound

          FERRY_PAYMENT_CHOICES = { 'pay_ferry' => 'Pay for the White Cliffs Ferry token' }.freeze

          def round_state
            super.merge(ferry_payer: nil)
          end

          def setup
            super
            @round.ferry_payer = nil
          end

          def actions(entity)
            return [] if entity&.company? && entity == @game.bbbt_private && choices_ability(entity).empty?
            return self.class::ACTIONS if ferry_payment?(entity)

            super
          end

          def choices_ability(company)
            return bbbt_choices if company == @game.bbbt_private
            return FERRY_PAYMENT_CHOICES if ferry_payment?(company)

            super
          end

          def process_choose_ability(action)
            return start_bbbt(action) if action.entity == @game.bbbt_private
            return pay_ferry_token(action) if ferry_payment?(action.entity)

            @game.acquire_swift_metropolitan_train!(@round.current_operator)
            ability = @game.abilities(action.entity, :choose_ability)
            action.entity.remove_ability(ability) if ability
          end

          private

          def ferry_payment?(company)
            return false if !company || company != @game.company_by_id('WS') || company.closed?
            return false if @round.ferry_payer || @round.tokened

            ferry = @game.company_by_id('WCF')
            !!ferry && !ferry.closed? && ferry.owner == company.owner &&
              @round.current_operator&.owner == company.owner && !!@game.abilities(ferry, :token)
          end

          def pay_ferry_token(action)
            raise GameError, 'Cannot use the private' unless FERRY_PAYMENT_CHOICES.key?(action.choice)

            @round.ferry_payer = action.entity
            @log << "#{action.entity.name} will pay for the White Cliffs Ferry token"
          end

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
