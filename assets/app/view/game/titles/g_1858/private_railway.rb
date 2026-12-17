# frozen_string_literal: true

require 'view/game/corporation'

module View
  module Game
    module G1858
      class PrivateRailway < View::Game::Corporation
        def render
          minor = @corporation

          select_minor = lambda do
            if @selectable
              selected_corporation = selected? ? nil : minor
              store(:selected_corporation, selected_corporation)
            end
          end

          header_style = {
            background: minor.color,
            color: minor.text_color,
            border: '1px solid',
            borderRadius: '5px',
            marginBottom: '0.5rem',
            fontSize: '90%',
          }
          description_style = {
            margin: '0.5rem 0',
            fontSize: '80%',
            textAlign: 'left',
            fontWeight: 'normal',
          }
          value_style = {
            float: 'left',
          }
          revenue_style = {
            float: 'right',
          }
          props = {
            style: {
              cursor: 'pointer',
              boxSizing: 'border-box',
              padding: '0.5rem',
              margin: '0.5rem 5px 0 0',
              textAlign: 'center',
              fontWeight: 'bold',
            },
            on: { click: select_minor },
          }
          if selected?
            props[:style][:backgroundColor] = 'lightblue'
            props[:style][:color] = 'black'
            props[:style][:border] = '1px solid'
          end

          children = [
            h(:div, { style: header_style }, @game.company_header(minor)),
            h(:div, minor.full_name),
            h(:div, { style: description_style }, @game.private_description(minor)),
            h(:div, { style: value_style }, "Value: #{@game.private_value(minor)}"),
            h(:div, { style: revenue_style }, "Revenue: #{@game.private_revenue(minor)}"),
          ]

          h('div.company.card', props, children)
        end
      end
    end
  end
end
