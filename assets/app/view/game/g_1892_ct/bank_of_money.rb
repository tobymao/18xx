# frozen_string_literal: true

require 'view/game/corporation'

module View
  module Game
    module G1892CT
      class BankOfMoney < Corporation
        def render
          select_corporation = lambda do
            store(:selected_corporation, selected? ? nil : @corporation) if @selectable
          end

          card_style = { cursor: 'pointer', display: @display }
          if selected?
            card_style[:backgroundColor] = 'lightblue'
            card_style[:color] = 'black'
            card_style[:border] = '1px solid'
          end

          children = [render_title, render_holdings, render_shares, render_loans]
          h('div.corp.card', { style: card_style, on: { click: select_corporation } }, children)
        end

        def render_holdings
          holdings_row_props = {
            style: {
              grid: '1fr / max-content 1fr',
              gap: '0 0.5rem',
              padding: '0.2rem 0.35rem',
              backgroundColor: color_for(:bg2),
              color: color_for(:font2),
            },
          }
          sym_props = { style: { fontSize: '1.5rem', fontWeight: 'bold' } }
          holdings_props = {
            style: {
              grid: '1fr / repeat(auto-fit, auto)',
              gridAutoFlow: 'column',
              justifyContent: 'space-evenly',
            },
          }

          notice = @game.bank_of_money_notice
          name = notice ? "#{@corporation.name} [#{notice}]" : @corporation.name

          h('div.corp__holdings', holdings_row_props, [
            h(:div, sym_props, name),
            h(:div, holdings_props, [
              render_header_segment(@game.format_currency(@corporation.share_price.price), 'CMV'),
              render_cash,
            ]),
          ])
        end

        def render_loans
          rows = [
            h('tr.ipo', [h('td.left', 'Prime Rate'), h('td.right', "#{@game.prime_rate}%")]),
            h('tr.ipo', [h('td.left', 'Loans Taken'), h('td.right', "#{@game.bom_loans_taken}/#{@game.bom_loan_count}")]),
          ]
          @game.prime_rate_changes.each do |prime_rate_change|
            change, count, rate = prime_rate_change
            rows << h(:tr, [
              h('td.left', "If #{count} more loan#{count == 1 ? '' : 's'} #{change}"),
              h('td.right', "#{rate}%"),
            ])
          end

          bucket_rows = @game.loan_table_rows.map do |bucket|
            rate, available, size = bucket
            h(:tr, [h('td.right', "#{rate}%"), h('td.right', "#{available} (#{size})")])
          end

          table_props = { style: { borderCollapse: 'collapse', marginTop: '0.3rem' } }
          h(:div, [
            h('table.center', table_props, [h(:tbody, rows)]),
            h('table.center', table_props, [
              h(:thead, [h(:tr, [h(:th, 'Rate'), h(:th, 'Available (Size)')])]),
              h(:tbody, bucket_rows),
            ]),
            h('table.center', table_props, [
              h(:thead, [h(:tr, [h(:th, 'Player Loans'), h(:th, 'Margin')])]),
              h(:tbody, render_margin_rows),
            ]),
          ])
        end

        def render_margin_rows
          @game.loan_margin_rows.map do |margin_row|
            min, max, margin = margin_row
            loans = if !max
                      "#{min}+"
                    elsif max == min
                      min.to_s
                    else
                      "#{min}–#{max}"
                    end
            h(:tr, [h('td.right', loans), h('td.right', "+#{margin}%")])
          end
        end
      end
    end
  end
end
