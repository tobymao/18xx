# frozen_string_literal: true

module View
  module Game
    class Help < Snabberb::Component
      needs :game

      def render
        help_text = @game.round.active_step&.help || ''
        return '' if help_text.empty?

        items = help_text.is_a?(Hash) ? [help_text] : Array(help_text)
        h('div', items.map { |item| item.is_a?(Hash) ? render_table(item) : h('div', item) })
      end

      private

      def render_table(table)
        header = h(:tr, table[:header].map { |cell| h(:th, cell) })
        rows = table[:rows].map { |row| h(:tr, row.map { |cell| render_cell(cell) }) }

        h('div', { style: { overflowX: 'auto', margin: '0.5rem 0' } }, [
          h(:table, [h(:thead, [header]), h(:tbody, rows)]),
        ])
      end

      def render_cell(cell)
        return h(:td, cell) unless cell.is_a?(Hash)

        style = cell[:highlight] ? { fontWeight: 'bold', border: '2px solid currentColor' } : {}
        h(:td, { style: style }, cell[:text])
      end
    end
  end
end
