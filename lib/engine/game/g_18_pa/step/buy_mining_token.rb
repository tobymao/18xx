# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18PA
      module Step
        class BuyMiningToken < Engine::Step::Base
          ACTIONS = %w[choose pass].freeze

          def actions(entity)
            return [] unless entity == current_entity
            return [] unless @game.can_buy_scranton_marker?(entity, false)

            ACTIONS
          end

          def auto_actions(entity)
            return if actions(entity).empty? || @game.connected_to_scranton?(entity)

            [Engine::Action::Pass.new(entity)]
          end

          def log_skip(entity)
            super if entity.corporation? && entity.type != :minor && @game.scranton_marker_available?
          end

          def description
            'Buy Scranton mining rights'
          end

          def choice_name
            'Buy mining rights'
          end

          def choices
            price = @game.format_currency(@game.class::SCRANTON_MARKER_COST)
            { 'buy' => "Buy a +#{price} mining rights token for #{price}" }
          end

          def process_choose(action)
            raise GameError, 'Choose the mining rights token' unless action.choice == 'buy'

            @game.buy_scranton_marker(action.entity)
            pass!
          end
        end
      end
    end
  end
end
