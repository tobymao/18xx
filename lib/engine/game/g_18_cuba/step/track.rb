# frozen_string_literal: true

require_relative '../../../step/track'
require_relative 'rent_fc_station'
require_relative 'skip_for_national'
require_relative 'tracker'

module Engine
  module Game
    module G18Cuba
      module Step
        class Track < Engine::Step::Track
          include G18Cuba::Step::Tracker
          include RentFcStation
          include SkipForNational

          def can_rent_fc_station?(entity)
            super && can_lay_tile?(entity)
          end

          def fc_rental_useful?(entity)
            @game.fc_rental_opens_hex?(entity)
          end
        end
      end
    end
  end
end
