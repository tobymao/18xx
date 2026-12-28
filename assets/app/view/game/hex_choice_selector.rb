# frozen_string_literal: true

require 'lib/radial_selector'
require 'lib/settings'
require 'view/game/actionable'

module View
  module Game
    class HexChoiceSelector < Snabberb::Component
      include Actionable
      include Lib::RadialSelector
      include Lib::Settings

      needs :tile_selector, store: true
      needs :zoom, default: 1
      needs :near_left_edge, default: false
      needs :near_right_edge, default: false
      needs :near_top_edge, default: false
      needs :near_bottom_edge, default: false

      EDGE_MARGIN = 260
      BOTTOM_EDGE_MARGIN = 220

      BASE_DISTANCE = 55

      CHAR_WIDTH = 7
      CANCEL_HALF_WIDTH = 15
      MIN_GAP = 10

      BASE_FONT_SIZE = 14
      BASE_PAD_V = 4
      BASE_PAD_H = 8

      LOGO_SIZE = 40

      MAX_ANGLE_PER_CHOICE = 70

      def fan_distance
        longest = @tile_selector.choices.values.grep(String).map(&:length).max.to_i
        return BASE_DISTANCE if longest.zero?

        needed = ((longest * CHAR_WIDTH) / 2.0) + BASE_PAD_H + CANCEL_HALF_WIDTH + MIN_GAP
        [BASE_DISTANCE, needed].max
      end

      def render
        angle, rotation = calc_angle_rotation(@near_left_edge, @near_right_edge, @near_top_edge, @near_bottom_edge)
        count = @tile_selector.choices.size
        if count > 1 && angle < FULL_CIRCLE
          capped = [(count - 1) * MAX_ANGLE_PER_CHOICE, angle].min
          rotation += (angle - capped) / 2.0
          angle = capped
        end
        distance = fan_distance * @zoom

        positioned = list_coordinates(@tile_selector.choices.to_a, distance, 0, angle, rotation)
        choices = positioned.map do |(choice, option), left, bottom|
          render_option(choice, option, left, bottom)
        end

        h(:div, { style: { position: 'absolute' } }, [*choices, render_cancel])
      end

      def render_option(choice, option, left, bottom)
        return render_logo(choice, option, left, bottom) if option.respond_to?(:logo)

        render_text(choice, option, left, bottom)
      end

      def render_text(choice, text, left, bottom)
        h('button.no_margin', {
            props: { innerHTML: text },
            style: fanned_style(left, bottom).merge(
              backgroundColor: default_for(:green),
              color: '#FFFFFF',
              fontSize: "#{BASE_FONT_SIZE * @zoom}px",
              padding: "#{BASE_PAD_V * @zoom}px #{BASE_PAD_H * @zoom}px",
              whiteSpace: 'nowrap',
            ),
            on: { click: -> { choose(choice) } },
          })
      end

      def render_logo(choice, option, left, bottom)
        size = "#{LOGO_SIZE * @zoom}px"
        h(:img, {
            attrs: { src: setting_for(:simple_logos, @game) ? option.simple_logo : option.logo, title: option.full_name },
            style: fanned_style(left, bottom).merge(width: size, height: size),
            on: { click: -> { choose(choice) } },
          })
      end

      def render_cancel
        h('button.no_margin', {
            props: { innerHTML: '✖' },
            style: fanned_style(0, 0).merge(
              backgroundColor: default_for(:red),
              color: '#FFFFFF',
              fontSize: "#{BASE_FONT_SIZE * @zoom}px",
              padding: "#{BASE_PAD_V * @zoom}px #{BASE_PAD_H * @zoom}px",
            ),
            on: { click: -> { store(:tile_selector, nil) } },
          })
      end

      def fanned_style(left, bottom)
        {
          position: 'absolute',
          left: "#{left}px",
          bottom: "#{bottom}px",
          transform: 'translate(-50%, 50%)',
          display: 'inline-block',
          width: 'max-content',
          cursor: 'pointer',
          filter: 'drop-shadow(3px 3px 2px #888)',
        }
      end

      def choose(choice)
        entity = @tile_selector.entity
        option = @tile_selector.choices[choice]

        dispatch = lambda do
          store(:tile_selector, nil, skip: true)
          process_action(Engine::Action::Choose.new(entity, choice: choice))
        end

        if (consenter = @game.consenter_for_choice(entity, choice, option))
          check_consent(entity, consenter, dispatch)
        else
          dispatch.call
        end
      end
    end
  end
end
