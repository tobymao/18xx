# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18OE
      module Step
        class BBBTResponse < Engine::Step::Base
          def active?
            !!@round.pending_bbbt_action
          end

          def blocks?
            active?
          end

          def active_entities
            active? ? [@game.bbbt_owner].compact : []
          end

          def actions(entity)
            active? && entity == @game.bbbt_owner ? %w[choose pass] : []
          end

          def choice_available?(entity)
            actions(entity).include?('choose')
          end

          def choices
            return {} unless active?

            return { 'reserve' => 'Reserve share' } if buying?

            { 'protect' => 'Protect share value' }
          end

          def choice_name
            if buying?
              "Reserve a share of #{corporation.name}? #{counterparty.name} is buying one"
            else
              "Protect #{corporation.name}'s share value? #{counterparty.name} is selling a share"
            end
          end

          def pass_description
            'Decline'
          end

          def description
            buying? ? 'Custodianship' : 'Share value protection'
          end

          def hide_corporations?
            true
          end

          def process_choose(action)
            raise GameError, 'Only the private owner may act' unless action.entity == @game.bbbt_owner

            target = corporation
            buying? ? reserve!(action) : protect!(action)
            @round.players_history[action.entity.player][target] << action
          end

          def process_pass(action)
            raise GameError, 'Only the private owner may act' unless action.entity == @game.bbbt_owner

            held = @round.pending_bbbt_action
            @round.pending_bbbt_action = nil
            @log << "#{action.entity.name} declines to respond with #{@game.bbbt_private.name}"
            process_held!(held)
          end

          private

          def held
            @round.pending_bbbt_action
          end

          def buying?
            held&.type == 'buy_shares'
          end

          def corporation
            held.bundle.corporation
          end

          def counterparty
            held.entity
          end

          def reserve!(action)
            raise GameError, 'Cannot reserve that share' unless action.choice == 'reserve'

            player = @game.bbbt_owner
            bought = held
            buyer = counterparty
            target = corporation
            @game.reserve_custodial_share!(target, player)
            reserved = @game.custodial_share(target)
            @round.pending_bbbt_action = nil
            if bought.bundle.shares.include?(reserved)
              @log << "#{buyer.name}'s purchase is cancelled; #{buyer.name} may act again"
            else
              process_held!(bought)
            end
          end

          def protect!(action)
            raise GameError, 'Cannot protect that share value' unless action.choice == 'protect'

            held_action = held
            seller = counterparty
            target = corporation
            @game.protect_share_value!(target, @game.bbbt_owner)
            @round.pending_bbbt_action = nil
            @log << "#{seller.name}'s sale does not move #{target.name}'s share value"
            process_held!(held_action)
          end

          def process_held!(action)
            if action.type == 'buy_shares'
              buy_step.process_buy_shares(action, held: true)
            else
              buy_step.process_sell_shares(action, held: true)
            end
          end

          def buy_step
            @round.steps.find { |step| step.is_a?(G18OE::Step::BuySellParShares) }
          end
        end
      end
    end
  end
end
