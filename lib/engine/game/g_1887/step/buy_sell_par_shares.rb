# frozen_string_literal: true

require_relative '../../g_1822/step/buy_sell_par_shares'

module Engine
  module Game
    module G1887
      module Step
        class BuySellParShares < G1822::Step::BuySellParShares
          SUPER_PASS = 'super_pass'

          def actions(entity)
            return super if entity.company?
            return [] unless entity == current_entity
            return %w[pass] if @game.super_pass_holder == entity

            actions = super
            actions << 'choose' if choice_available?(entity) && !actions.empty?
            actions
          end

          def auto_actions(entity)
            return [Engine::Action::Pass.new(entity)] if @game.super_pass_holder == entity

            super
          end

          def choice_available?(entity)
            entity.player? && @game.super_pass_holder.nil? && @round.current_actions.empty? && @bid_actions.zero?
          end

          def choices
            {
              SUPER_PASS => "Super-pass (take #{@game.format_currency(@game.class::SUPER_PASS_CASH)}, " \
                            'then pass for the rest of the round)',
            }
          end

          def choice_name
            'Super-pass'
          end

          def process_choose(action)
            entity = action.entity
            raise GameError, 'The super-pass is not available' unless choice_available?(entity)

            @game.take_super_pass!(entity)
            pass!
          end
        end
      end
    end
  end
end
