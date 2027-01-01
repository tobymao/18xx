# frozen_string_literal: true

require 'view/game/corporation'
require 'view/game/titles/g_1873/mine_card'

module View
  module Game
    module G1873
      class PublicMine < View::Game::Corporation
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

          children = [render_title, render_mine_holdings, render_shares]

          children << render_owned_other_shares if @corporation.corporate_shares.any?
          children << render_submines(use_checkboxes: false)
          children << render_mine_status

          h('div.corp.card', { style: card_style, on: { click: select_mine } }, children)
        end
      end
    end
  end
end
