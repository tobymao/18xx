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

          def auto_actions(entity)
            return if get_tile_lay(entity) || actions(entity).include?('choose')
            return if !@game.issuable_shares(entity).empty? && !fc_rentable_cities(entity).empty?
            return if @game.commissioners.any? { |company| commissioner_usable?(company) }

            [Engine::Action::Pass.new(entity)]
          end

          def commissioner_usable?(company)
            return false unless (step = @round.step_for(company, 'lay_tile'))

            @game.hexes.any? { |hex| step.available_hex(company, hex) && !step.upgradeable_tiles(company, hex).empty? }
          end
        end
      end
    end
  end
end
