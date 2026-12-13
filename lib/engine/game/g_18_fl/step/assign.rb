# frozen_string_literal: true

require_relative '../../../step/assign'

module Engine
  module Game
    module G18FL
      module Step
        class Assign < Engine::Step::Assign
          def process_assign(action)
            return process_legacy_assign(action) if @game.loading && action.target.is_a?(Engine::Corporation)

            super
            company = action.entity
            @game.current_entity.assign!(company.id)
            @log << "#{company.name} is assigned to #{@game.current_entity.name}"
            company.close!
          end

          # Before #12770 the POSC was assigned to a corporation instead of a port hex.
          # Games started before that still contain the old action, so replay it as it was processed then.
          def process_legacy_assign(action)
            company = action.entity
            corporation = action.target
            corporation.assign!(company.id)
            @log << "#{company.name} is assigned to #{corporation.name}"
            company.close!
          end
        end
      end
    end
  end
end
