# frozen_string_literal: true

require 'view/game/alternate_corporations'

module View
  module Game
    module G1873
      module MineCard
        include AlternateCorporations

        def render_mine_holdings
          holdings_row_props = {
            style: {
              grid: '1fr / max-content minmax(max-content, 1fr) minmax(4rem, max-content)',
              gap: '0 0.5rem',
              padding: '0.2rem 0.2rem 0.2rem 0.35rem',
              backgroundColor: color_for(:bg2),
              color: color_for(:font2),
            },
          }

          sym_props = {
            attrs: {
              title: 'Corporation Symbol',
            },
            style: {
              fontSize: '1.5rem',
              fontWeight: 'bold',
            },
          }

          holdings_props = {
            style: {
              grid: '1fr / repeat(auto-fit, auto)',
              gridAutoFlow: 'column',
              gap: '0 0.5rem',
              justifyContent: 'space-evenly',
              justifySelf: 'normal',
            },
          }

          children = [render_cash]
          children << h('div.nowrap', "Inc: #{@game.format_currency(@game.mine_revenue(@corporation))}")

          h('div.corp__holdings', holdings_row_props, [
            h(:div, sym_props, @corporation.name),
            h(:div, holdings_props, children),
          ])
        end

        def render_mine_status
          operating_props = {
            style: {
              grid: '1fr / repeat(2, max-content)',
              justifyContent: 'center',
              backgroundColor: color_for(:bg2),
              color: color_for(:font2),
            },
          }

          status_props = {
            style: {
              justifyContent: 'center',
              backgroundColor: color_for(:bg2),
              color: color_for(:font2),
            },
          }

          subchildren = render_operating_order
          subchildren << h(:div, operating_props, [render_revenue_history]) if @corporation.operating_history.any?
          subchildren << h(:div, @game.status_str(@corporation)) if @game.status_str(@corporation)

          h(:div, status_props, subchildren)
        end
      end
    end
  end
end
