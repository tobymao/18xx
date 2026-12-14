# frozen_string_literal: true

require_relative '../../../action/skip'
require_relative '../../../step/token'
require_relative 'skip_for_national'

module Engine
  module Game
    module G18Cuba
      module Step
        class Token < Engine::Step::Token
          include SkipForNational

          def setup
            super
            @fc_rentable_cities = nil
            @fc_rentals = []
          end

          def actions(entity)
            return super unless can_rent_fc_station?(entity)
            return super | %w[choose pass skip] if @game.loading
            return super | %w[choose pass] unless fc_rentable_cities(entity).empty?

            actions = super
            actions.empty? ? %w[skip] : actions
          end

          def auto_actions(entity)
            [Engine::Action::Skip.new(entity)] if entity == current_entity && actions(entity) == %w[skip]
          end

          def process_skip(action)
            log_skip(action.entity)
            pass!
          end

          def can_rent_fc_station?(entity)
            current_entity == entity &&
              entity.type == :major &&
              !@round.tokened &&
              !(tokens = available_tokens(entity)).empty? &&
              min_token_price(tokens) + @game.class::FC_STATION_RENT <= buying_power(entity) &&
              @game.fc_station_blocks?(entity)
          end

          def fc_rentable_cities(entity)
            (@fc_rentable_cities ||= {})[entity] ||= @game.fc_rentable_cities(entity)
          end

          def choice_name
            'Rent FC stations'
          end

          def choices
            rent = @game.format_currency(@game.class::FC_STATION_RENT)
            fc_rentable_cities(current_entity).to_h do |city|
              [city.id, "Rent FC station in #{city.hex.name} (#{rent})"]
            end
          end

          def process_choose(action)
            city = rental_city(action)
            raise GameError, 'Cannot rent this FC station' unless city

            @game.rent_fc_station!(action.entity, city)
            @fc_rentals << city
            @fc_rentable_cities = nil
          end

          def rental_city(action)
            return @game.city_by_id(action.choice) if @game.loading

            fc_rentable_cities(action.entity).find { |c| c.id == action.choice }
          end

          def pass!
            entity = current_entity
            super
            @game.end_fc_station_rentals!(entity, @fc_rentals)
            @fc_rentals = []
            @fc_rentable_cities = nil
          end
        end
      end
    end
  end
end
