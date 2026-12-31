# frozen_string_literal: true

require 'view/game/part/base'
require 'view/game/part/large_item'
require 'lib/hex'
require 'lib/settings'

module View
  module Game
    module Part
      class FutureLabel < Base
        include Lib::Settings
        include LargeItem

        LARGE_RADIUS = 18
        DELTA_X = (LARGE_RADIUS * 2) + 2

        def preferred_render_locations
          if layout == :flat
            LARGE_ITEM_LOCATIONS
          else
            POINTY_LARGE_ITEM_LOCATIONS
          end
        end

        def load_from_tile
          # multiple future labels, or future labels + large icons not supported
          @future_label = @tile.future_label
        end

        def radius
          @future_label.size || LARGE_RADIUS
        end

        def fixed_location
          [@future_label.x, @future_label.y] if @tile.preprinted && @future_label.x && @future_label.y
        end

        def render_location
          @render_location ||=
            if (position = fixed_location)
              { x: position[0], y: position[1], region_weights: {} }
            else
              super
            end
        end

        def render_part
          radius = self.radius
          dx = radius.round(2)
          dy = radius.round(2)

          color = color_for(@future_label.color) || Lib::Hex::COLOR[@future_label.color || 'white']
          children = [h(:g, [
            h(:polygon,
              attrs: { points: hex_points(radius, dx, dy), fill: color }),
            h('text.tile__text',
              { attrs: { x: dx, y: dy } },
              @future_label.label.to_s),
          ].compact)]

          h(:g, { attrs: { transform: "#{rotation_for_layout} translate(#{-radius} #{-radius})" } }, [
              h(:g, { attrs: { transform: translate } }, children),
            ])
        end
      end
    end
  end
end
