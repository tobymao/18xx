# frozen_string_literal: true

require_relative '../../corporation'

module Engine
  module Game
    module G1880
      class Corporation < Engine::Corporation
        attr_accessor :building_permits, :fully_funded

        def floated?
          return false if @par_pending

          @floated
        end

        def float!
          @floated = true
        end

        def percent_to_float
          return 0 if @floated

          (@float_percent - (owner&.percent_of(self) || 0)).clamp(0, @ipo_owner.percent_of(self))
        end
      end
    end
  end
end
