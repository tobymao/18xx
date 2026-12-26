# frozen_string_literal: true

module View
  module Game
    class Help < Snabberb::Component
      needs :game

      def render
        step = @game.round.active_step
        if step.respond_to?(:help_view) && (view = step.help_view)
          return h(View::Game.const_get(view), game: @game)
        end

        help_text = step&.help || ''
        return '' if help_text.empty?

        h('div', Array(help_text).map { |l| h('div', l) })
      end
    end
  end
end
