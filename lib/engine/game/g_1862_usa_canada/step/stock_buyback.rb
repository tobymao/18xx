# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1862UsaCanada
      module Step
        class StockBuyback < Engine::Step::Base
          ACTIONS = %w[choose pass].freeze

          def description
            'Stock Buyback (Aktienrückkauf)'
          end

          def pass_description
            'Skip Buyback'
          end

          def actions(entity)
            return [] unless entity == current_entity
            return [] unless buyback_available?(entity)

            ACTIONS
          end

          def choice_name
            half = @game.buyback_half_price(current_entity)
            "Stock Buyback — shareholders receive #{@game.format_currency(half)} per 10% " \
              '+ halved certificate. Choose the bond (Schuldschein):'
          end

          def choices
            @game.buyback_bond_options(current_entity).to_h do |amount|
              [amount.to_s, amount.zero? ? 'No bond (pay from treasury)' : "Bond #{@game.format_currency(amount)}"]
            end
          end

          def process_choose(action)
            entity = action.entity
            @game.record_bond!(entity, action.choice.to_i)
            @game.execute_buyback_payout!(entity)
            pass!
          end

          def process_pass(_action)
            pass!
          end

          def log_skip(_entity); end

          private

          def buyback_available?(entity)
            @game.phase.name.to_i >= 3 &&
              !@game.buyback_done?(entity) &&
              !entity.share_price.nil?
          end
        end
      end
    end
  end
end
