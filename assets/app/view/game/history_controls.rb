# frozen_string_literal: true

require 'lib/params'
require 'view/link'
require 'view/game/actionable'

module View
  module Game
    class HistoryControls < Snabberb::Component
      include Actionable

      needs :last_action_id, default: 0
      needs :game, store: true
      needs :round_history, default: nil, store: true

      def render
        return h(:div) if @last_action_id.zero?

        divs = [h(:h3, { style: { margin: '0', justifySelf: 'left' } }, 'History')]
        cursor = Lib::Params['action']&.to_i
        current_id = cursor || @game.last_game_action_id
        style_extra = { padding: '0.2rem 0.5rem', width: '100%' }
        my_action_style = { gridRowStart: '2', gridColumnEnd: 'span 2', **style_extra }

        unless cursor&.zero?
          divs << history_link('|<', 'Start', 0, style_extra, true, 'Home')
          if (last_round = cursor ? @game.round_history.reverse.find { |rh| rh < cursor } : @game.round_history[-1])
            divs << history_link('<<', 'Previous Round', last_round,
                                 { gridColumnStart: '3', **style_extra }, true, 'ArrowUp')
          end

          prev_action =
            if @game.exception
              @game.last_processed_action
            else
              previous_action_id(action_ids, current_id) || 0
            end
          divs << history_link('<', 'Previous Action', prev_action,
                               { gridColumnStart: '4', **style_extra }, true, 'ArrowLeft')
          if (my_previous_action = previous_action_id(my_action_ids, current_id))
            divs << history_link('My <', 'My Previous Action', my_previous_action,
                                 { gridColumnStart: '3', **my_action_style }, true, 'Shift+ArrowLeft')
          end
        end

        if cursor && !@game.exception
          divs << history_link('>', 'Next Action', live_action_id(next_action_id(action_ids, cursor)),
                               { gridColumnStart: '5', **style_extra }, true, 'ArrowRight')
          if (my_next_action = next_action_id(my_action_ids, cursor))
            divs << history_link('My >', 'My Next Action', live_action_id(my_next_action),
                                 { gridColumnStart: '5', **my_action_style }, true, 'Shift+ArrowRight')
          end
          store(:round_history, @game.round_history, skip: true) unless @round_history
          if (next_round = @round_history.find { |rh| rh > cursor })
            divs << history_link('>>', 'Next Round', next_round,
                                 { gridColumnStart: '6', **style_extra }, true, 'ArrowDown')
          end
          divs << history_link('>|', 'Current Action', nil, { gridColumnStart: '7', **style_extra }, true, 'End')
        end

        props = {
          style: {
            display: 'grid',
            grid: '1fr / 4.2rem repeat(6, minmax(2rem, 2.5rem))',
            justifyItems: 'center',
            gap: '0.3rem 0.5rem',
          },
        }

        h(:div, props, divs)
      end

      private

      def previous_action_id(ids, current_id)
        ids.reverse.find { |id| id < current_id }
      end

      def next_action_id(ids, current_id)
        ids.find { |id| id > current_id }
      end

      def live_action_id(action_id)
        action_id unless action_id == @last_action_id
      end

      def action_ids
        @action_ids ||= game_actions.map { |action| action['id'] }
      end

      def my_action_ids
        @my_action_ids ||=
          if !hotseat? && @user && @game.player_by_id(@user['id'])
            game_actions.select { |action| action['user'] == @user['id'] }.map { |action| action['id'] }
          else
            []
          end
      end

      def game_actions
        @game_actions ||= @game.class.filtered_actions(@game_data['actions']).first.select do |action|
          action && action['type'] != 'message'
        end
      end
    end
  end
end
