# frozen_string_literal: true

require_relative '../../../step/track'
require_relative 'acquire_va_tunnel_coal_marker'

module Engine
  module Game
    module G1828
      module Step
        class Track < Engine::Step::Track
          include AcquireVaTunnelCoalMarker

          def update_token!(action, entity, tile, old_tile)
            if action.hex.id == 'E15'
              if (token = tile.cities.flat_map(&:tokens).compact.first)
                # If there are blocking tokens in both cities, no decisions to be made
                return if @game.blocking_token?(token)

                # Otherwise, the token owner gets to decide the token location
                entity = token.corporation
              elsif old_tile.paths.empty?
                erie = @game.corporation_by_id('ERIE')
                if @game.corporations.include?(erie)
                  @game.place_home_token(erie) if erie.floated?
                elsif (system = @game.corporations.find { |c| c.system? && c.corporations.include?(erie) })
                  @game.place_home_token(system, erie) if system.floated?
                end
              end
            end

            super
          end
        end
      end
    end
  end
end
