# frozen_string_literal: true

require_relative '../../../step/special_track'
require_relative 'tracker'

module Engine
  module Game
    module G18Cuba
      module Step
        class SpecialTrack < Engine::Step::SpecialTrack
          include G18Cuba::Step::Tracker

          def setup
            super
            @round.commissioner_used = false
          end

          def round_state
            super.merge(commissioner_used: false)
          end

          def process_lay_tile(action)
            super
            @round.commissioner_used = true
          end
        end
      end
    end
  end
end
