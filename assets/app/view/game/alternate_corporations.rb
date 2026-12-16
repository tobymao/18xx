# frozen_string_literal: true

module View
  module Game
    module AlternateCorporations
      def render_mine_machines(mine)
        machine_size = @game.machine_size(mine)
        switcher_size = @game.switcher_size(mine) || 0

        # this will create a reasonable contrast color to work with any background color
        highlight_color = convert_hex_to_rgba(contrast_on(color_for(:bg)), 0.3)

        highlight_prop = { style: { border: "2px solid #{color_for(:font)}" } }
        shade_prop = { style: { backgroundColor: highlight_color } }
        shade_highlight_prop = { style: { border: "2px solid #{color_for(:font)}", backgroundColor: highlight_color } }
        machine_row = @game.minor_info[mine][:machine_revenue].map.with_index do |mr, idx|
          if (idx == machine_size - 1) && (@game.connected_mine?(mine) || idx.zero?)
            h('td.padded_number', highlight_prop, mr)
          elsif idx == machine_size - 1
            h('td.padded_number', shade_highlight_prop, mr)
          elsif @game.connected_mine?(mine) || idx.zero?
            h('td.padded_number', mr)
          else
            h('td.padded_number', shade_prop, mr)
          end
        end
        switcher_row = @game.minor_info[mine][:switcher_revenue].map.with_index do |sr, idx|
          if idx == switcher_size - 2 && @game.connected_mine?(mine)
            h('td.padded_number', highlight_prop, sr)
          elsif idx == switcher_size - 2
            h('td.padded_number', shade_highlight_prop, sr)
          elsif @game.connected_mine?(mine)
            h('td.padded_number', sr)
          else
            h('td.padded_number', shade_prop, sr)
          end
        end
        if @game.connected_mine?(mine)
          switcher_row.unshift(h('td.padded_number', ' '))
        else
          switcher_row.unshift(h('td.padded_number', shade_prop, ' '))
        end
        rows = [
          h('tr', [
            h('td', "#{@game.machine_size(mine)}M"),
            *machine_row,
          ]),
          h('tr', [
            h('td', @game.switcher(mine) ? "#{@game.switcher_size(mine)}S" : '!S'),
            *switcher_row,
          ]),
        ]

        props = { style: { borderCollapse: 'collapse' } }

        h('table.center', props, [
          h(:tbody, rows),
        ])
      end

      def render_submines(use_checkboxes: true)
        mines = @game.public_mine_mines(@corporation)

        row_props = { style: { border: "1px solid #{color_for(:font)}" } }

        item_props = { style: { verticalAlign: 'middle' } }

        rows = mines.map do |m|
          logo_props = {
            attrs: {
              src: m.logo,
            },
            style: {
              paddingRight: '1px',
              paddingLeft: '1px',
              height: '20px',
            },
          }

          row_children = [h('td', item_props, [h(:img, logo_props)])]
          if use_checkboxes
            checkbox = h(
              'input.no_margin',
              style: {
                width: '1rem',
                height: '1rem',
                padding: '0 0 0 0.2rem',
              },
              attrs: {
                type: 'checkbox',
                id: "mine_#{m.name}",
                name: "mine_#{m.name}",
              }
            )
            row_children << h('td', item_props, [checkbox])
            @slot_checkboxes[@game.get_slot(@corporation, m)] = checkbox
          end
          row_children << h('td', item_props, [render_mine_machines(m)])

          h('tr', row_props, row_children)
        end

        empty_cell_props = { style: { minHeight: '1rem' } }

        rows += Array.new((@game.corporation_info[@corporation][:slots] - mines.size)) do |_i|
          h('tr', row_props, [
            h('td', { attrs: { colspan: '3' } }, [h('div', empty_cell_props, '(empty slot)')]),
          ])
        end

        table_props = { style: { borderCollapse: 'collapse' } }

        step = @game.round.active_step
        text = ''
        text = step.checkbox_prompt if step.respond_to?(:checkbox_prompt) && use_checkboxes

        h('div', { style: { padding: '0.5rem' } }, [
          text,
          h('table.center', table_props, [
            h(:tbody, [
              *rows,
            ]),
          ]),
        ])
      end
    end
  end
end
