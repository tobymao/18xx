# frozen_string_literal: true

require_relative '../../../action/skip'
require_relative '../../../step/token'
require_relative 'rent_fc_station'
require_relative 'skip_for_national'

module Engine
  module Game
    module G18Cuba
      module Step
        class Token < Engine::Step::Token
          include RentFcStation
          include SkipForNational

          def actions(entity)
            actions = super
            return actions unless can_rent_fc_station?(entity)

            actions |= %w[skip] if actions.empty? || @game.loading
            actions
          end

          def auto_actions(entity)
            [Engine::Action::Skip.new(entity)] if entity == current_entity && actions(entity) == %w[skip]
          end

          def process_skip(action)
            log_skip(action.entity)
            pass!
          end

          def can_rent_fc_station?(entity)
            super &&
              !@round.tokened &&
              !(tokens = available_tokens(entity)).empty? &&
              min_token_price(tokens) + @game.class::FC_STATION_RENT <= buying_power(entity)
          end

          def fc_rental_useful?(entity)
            @game.fc_rental_opens_city?(entity)
          end
        end
      end
    end
  end
end
