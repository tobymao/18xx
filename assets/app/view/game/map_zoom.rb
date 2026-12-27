# frozen_string_literal: true

require 'lib/storage'
require 'lib/settings'

module View
  module Game
    class MapZoom < Snabberb::Component
      include Lib::Settings

      needs :map_zoom, default: nil, store: true
      needs :show_background, default: nil, store: true

      def render
        on_click = lambda do |z|
          lambda do
            store(:map_zoom, z)
            Lib::Storage['map_zoom'] = z
          end
        end

        props = {
          style: {
            background: color_for(:bg),
            display: 'inline-block',
            padding: '0 2px 2px 0',
            borderRadius: '5px',
            marginTop: '8px',
          },
        }

        h(:div, [
          h('div#map_zoom.inline-block', props, [
            render_button('-', "Zoom to #{(@map_zoom / 0.011).round} % – hotkey: -", on_click.call(@map_zoom / 1.1)),
            render_button('0', 'Reset zoom to 100 % – hotkey: 0', on_click.call(1)),
            render_button('+', "Zoom to #{(@map_zoom * 110).round} % – hotkey: +", on_click.call(@map_zoom * 1.1)),
          ]),
          *background_button,
          h(:span, { style: { marginLeft: '0.5rem', fontSize: '12px', opacity: '0.55', verticalAlign: 'middle' } }, zoom_hint),
        ])
      end

      def background_button
        return [] if @show_background.nil?

        on_click = lambda do
          Lib::Storage['show_background'] = !@show_background
          store(:show_background, !@show_background)
        end

        props = {
          attrs: { title: "#{@show_background ? 'Hide' : 'Show'} the map background" },
          style: { height: '1.5rem', margin: '0 0 0 0.5rem' },
          on: { click: on_click },
        }

        [h('button#map_background.small', props, "Background #{@show_background ? '✅' : '❌'}")]
      end

      def zoom_hint
        touch = `window.matchMedia('(pointer: coarse)').matches === true`
        return 'Pinch to zoom' if touch

        mac = `typeof navigator !== 'undefined' && /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent)`
        "#{mac ? '⌘' : 'Ctrl'} + scroll to zoom"
      end

      def render_button(text, title, action)
        props = {
          attrs: {
            title: title,
          },
          style: {
            height: '1.5rem',
            width: '1.5rem',
            marginTop: '0',
            padding: '0',
          },
          on: {
            click: action,
          },
        }

        h("button#zoom#{text}.small", props, text)
      end
    end
  end
end
