# frozen_string_literal: true

require 'view/game/part/base'
require 'view/game/part/small_item'
require 'lib/settings'

module View
  module Game
    module Part
      class Icons < Base
        include SmallItem
        include Lib::Settings

        ICON_RADIUS = 16
        DELTA_X = (ICON_RADIUS * 2) + 2

        needs :game, default: nil, store: true

        def render_location
          @render_location ||=
            begin
              locations = @loc ? preferred_render_locations_by_loc : preferred_render_locations
              locations.min_by.with_index do |t, i|
                [combined_cost(t[:region_weights_in] || t[:region_weights]), overlaps_revenue?(t) ? 1 : 0, i]
              end
            end
        end

        def icon_x_offset(index)
          ((index - ((@icons.size - 1) / 2.0)) * -DELTA_X).round(2)
        end

        def overlaps_revenue?(location)
          return false unless @revenue_circles

          @icons.each_with_index do |_icon, index|
            x = location[:x] + icon_x_offset(index)
            y = location[:y]
            return true if @revenue_circles.any? { |circle| overlaps_circle?(circle, x, y) }
          end
          false
        end

        def overlaps_circle?(circle, icon_x, icon_y)
          local_x = circle[:x]
          local_y = circle[:y]
          angle = angle_for_layout
          unless angle.zero?
            radians = -angle * Math::PI / 180
            cos = Math.cos(radians)
            sin = Math.sin(radians)
            local_x, local_y = (local_x * cos) - (local_y * sin), (local_x * sin) + (local_y * cos)
          end
          closest_x = local_x.clamp(icon_x - ICON_RADIUS, icon_x + ICON_RADIUS)
          closest_y = local_y.clamp(icon_y - ICON_RADIUS, icon_y + ICON_RADIUS)
          (((local_x - closest_x)**2) + ((local_y - closest_y)**2)) < (circle[:r]**2)
        end

        def preferred_render_locations
          if layout == :pointy && @icons.one?
            POINTY_SMALL_ITEM_LOCATIONS
          elsif layout == :pointy
            POINTY_WIDE_ITEM_LOCATIONS
          elsif layout == :flat && @icons.one?
            SMALL_ITEM_LOCATIONS
          else
            WIDE_ITEM_LOCATIONS
          end
        end

        def parts_for_loc
          @icons
        end

        def load_from_tile
          @icons = @tile.icons.select { |i| !i.large && (i.loc == @loc) && !i.hidden }
          @num_cities = @tile.cities.size
        end

        def render_part
          simple_logos = setting_for(:simple_logos, @game)
          children = @icons.map.with_index do |icon, index|
            h(:image,
              attrs: {
                href: image_for(icon, simple_logos),
                x: icon_x_offset(index),
                width: "#{ICON_RADIUS * 2}px",
                height: "#{ICON_RADIUS * 2}px",
              })
          end

          h(:g, { attrs: { transform: "#{rotation_for_layout} translate(#{-ICON_RADIUS} #{-ICON_RADIUS})" } }, [
              h(:g, { attrs: { transform: translate } }, children),
            ])
        end

        def image_for(icon, simple_logos)
          return icon.image unless simple_logos

          token = @tile.hex&.tokens&.find { |t| t.corporation.id == icon.name && t.logo == icon.image }
          token&.simple_logo || icon.image
        end
      end
    end
  end
end
