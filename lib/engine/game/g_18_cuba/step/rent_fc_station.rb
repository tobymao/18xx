# frozen_string_literal: true

module Engine
  module Game
    module G18Cuba
      module Step
        module RentFcStation
          def setup
            super
            @fc_rentable_cities = nil
          end

          def actions(entity)
            actions = super
            return actions unless can_rent_fc_station?(entity)
            return actions if !@game.loading && fc_rentable_cities(entity).empty?

            actions | %w[choose pass]
          end

          def can_rent_fc_station?(entity)
            current_entity == entity &&
              entity.type == :major &&
              !entity.placed_tokens.empty? &&
              @game.class::FC_STATION_RENT <= buying_power(entity) &&
              @game.fc_station_blocks?(entity)
          end

          def fc_rentable_cities(entity)
            @fc_rentable_cities ||= fc_rental_useful?(entity) ? @game.fc_blocking_cities(entity) : []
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
            @fc_rentable_cities = nil
          end

          def rental_city(action)
            return @game.city_by_id(action.choice) if @game.loading

            fc_rentable_cities(action.entity).find { |c| c.id == action.choice }
          end

          def pass!
            entity = current_entity
            super
            @game.end_fc_station_rentals!(entity)
          end
        end
      end
    end
  end
end
