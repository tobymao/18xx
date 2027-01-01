# frozen_string_literal: true

require 'view/game/corporation'
require 'view/game/titles/g_1873/mine_card'

module View
  module Game
    module G1873
      class IndependentMine < View::Game::Corporation
        include MineCard

        def render
          select_mine = lambda do
            if @selectable
              selected_corporation = selected? ? nil : @corporation
              store(:selected_corporation, selected_corporation)
            end
          end

          card_style = {
            cursor: 'pointer',
          }

          card_style[:display] = @display

          unless @interactive
            factor = color_for(:bg2).to_s[1].to_i(16) > 7 ? 0.3 : 0.6
            card_style[:backgroundColor] = convert_hex_to_rgba(color_for(:bg2), factor)
            card_style[:border] = '1px dashed'
          end

          card_style[:border] = '4px solid' if @game.round.entities_on_turn.include?(@corporation)

          if selected?
            card_style[:backgroundColor] = 'lightblue'
            card_style[:color] = 'black'
            card_style[:border] = '1px solid'
          end

          children = [
            render_mine_title,
            render_mine_holdings,
            render_mine_machines(@corporation),
            render_mine_status,
          ]

          h('div.corp.card', { style: card_style, on: { click: select_mine } }, children)
        end

        def render_mine_title
          title_row_props = {
            style: {
              grid: '1fr / auto 1fr auto',
              gap: '0 0.4rem',
              padding: '0.2rem 0.35rem',
              background: @corporation.color,
              color: @corporation.text_color,
              height: '2.4rem',
            },
          }
          logo_props = {
            attrs: { src: logo_for_user(@corporation) },
            style: {
              height: '1.6rem',
              width: '1.6rem',
              padding: '1px',
              border: '2px solid currentColor',
              borderRadius: '0.5rem',
            },
          }
          children = [
            h(:img, logo_props),
            h('div.title', @corporation.full_name),
            h(:div, "Value: #{@game.format_currency(@game.minor_info[@corporation][:value])}"),
          ]

          h('div.corp__title', title_row_props, children)
        end
      end
    end
  end
end
