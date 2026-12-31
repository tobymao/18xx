# frozen_string_literal: true

require 'view/game/actionable'

module View
  module Game
    class UndoButton < Snabberb::Component
      include Actionable

      def render
        revealed = @game.undo_possible && undo_crosses_revealed_bid?
        h('button#undo',
          {
            attrs: {
              disabled: !@game.undo_possible || revealed,
              title: revealed ? 'Cannot undo a revealed auction' : 'Undo – shortcut: ctrl+z',
            },
            on: {
              click: -> { process_action(Engine::Action::Undo.new(@game.current_entity)) },
            },
            style: {
              marginTop: 'inherit',
            },
          },
          'Undo')
      end
    end
  end
end
