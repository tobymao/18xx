# frozen_string_literal: true

require 'lib/settings'

module View
  module Game
    module G18OE
      class TrackHelp < Snabberb::Component
        include Lib::Settings

        needs :game

        def render
          data = @game.round.active_step.track_help_data
          return '' unless data

          children = []
          children << h(:div, { style: { fontWeight: 'bold', marginBottom: '0.2rem' } }, used_text(data))
          children << h(:div, { style: { display: 'flex', flexWrap: 'wrap', gap: '0.25rem' } }, cost_chips(data))
          unless data[:red_zones].empty?
            children << h(:div, { style: { marginTop: '0.2rem' } }, "Red zones: #{data[:red_zones].join(', ')}")
          end
          h(:div, { style: { margin: '0.25rem 0' } }, children)
        end

        private

        def used_text(data)
          text = "Used #{data[:used]}/#{data[:total]} track points"
          return text if data[:terrain_points].empty?

          points = data[:terrain_points].map { |color| "1 #{color}-terrain point" }.join(' + ')
          "#{text} + #{points} (yellow lays only)"
        end

        def cost_chips(data)
          costs = data[:costs]
          entries = [
            "Yellow #{costs[:yellow]}",
            "Upgrade #{costs[:upgrade]}",
          ]
          entries << "Upgrade without cities #{costs[:upgrade_without_cities]}" if costs[:upgrade_without_cities]
          entries << "Metropolis yellow #{costs[:metropolis_yellow]}"
          entries << "Metropolis upgrade #{costs[:metropolis_upgrade]}"
          entries << 'Right-of-Way green lay: all remaining points' if data[:right_of_way]
          entries.map { |entry| cost_chip(entry) }
        end

        def cost_chip(text)
          border_color = convert_hex_to_rgba(color_for(:font), 0.3)
          background_color = convert_hex_to_rgba(color_for(:font), 0.07)
          h(:span, {
              style: {
                padding: '0.1rem 0.4rem',
                border: "1px solid #{border_color}",
                borderRadius: '0.3rem',
                backgroundColor: background_color,
                fontSize: '0.9rem',
              },
            }, text)
        end
      end
    end
  end
end
