# frozen_string_literal: true

require 'lib/settings'

module View
  module Game
    module G18OE
      class ZoneHelp < Snabberb::Component
        include Lib::Settings

        needs :game

        def render
          data = @game.round.active_step.track_rights_help_data
          return '' unless data

          children = []
          children << h(:div, { style: { marginBottom: '0.25rem' } }, data[:intro]) if data[:intro]
          children << h(:div, { style: { fontWeight: 'bold', marginBottom: '0.15rem' } }, 'Available track rights zones')
          children << if data[:zones].empty?
                        h(:div, 'No track rights zones left.')
                      else
                        h(:div, { style: zone_grid_style }, data[:zones].map { |zone| render_zone(zone) })
                      end
          unless data[:removed_regionals].empty?
            children << h(:div, { style: { marginTop: '0.25rem' } },
                          "Removed regionals: #{data[:removed_regionals].join(', ')}.")
          end
          h(:div, { style: { margin: '0.25rem 0' } }, children)
        end

        private

        def zone_grid_style
          {
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(17rem, 1fr))',
            gap: '0.25rem 0.5rem',
          }
        end

        def render_zone(zone)
          border_color = convert_hex_to_rgba(color_for(:font), 0.3)
          background_color = convert_hex_to_rgba(color_for(:font), 0.07)
          h(:div, {
              style: {
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'baseline',
                gap: '0.5rem',
                padding: '0.1rem 0.4rem',
                border: "1px solid #{border_color}",
                borderRadius: '0.3rem',
                backgroundColor: background_color,
                fontSize: '0.9rem',
              },
            }, [
              h(:span, "#{zone[:name]} (#{zone[:code]})"),
              h(:span, { style: { whiteSpace: 'nowrap', fontWeight: 'bold' } },
                "#{zone[:chits]} #{zone[:chits] == 1 ? 'chit' : 'chits'} left"),
            ])
        end
      end
    end
  end
end
