# frozen_string_literal: true

# backtick_javascript: true

require 'game_manager'
require 'lib/params'
require 'lib/storage'

module View
  module Game
    module Actionable
      def self.included(base)
        base.needs :game_data, default: {}, store: true
        base.needs :game, store: true
        base.needs :flash_opts, default: {}, store: true
        base.needs :confirm_opts, default: {}, store: true
        base.needs :connection, store: true, default: nil
        base.needs :user, store: true, default: nil
        base.needs :tile_selector, default: nil, store: true
        base.needs :selected_company, default: nil, store: true
        base.needs :selected_combos, default: [], store: true
        base.needs :selected_corporation, default: nil, store: true
        base.needs :app_route, default: nil, store: true
        base.needs :round_history, default: nil, store: true
        base.needs :selected_action_id, default: nil, store: true
        base.needs :show_hand, default: false, store: true
        base.needs :confirmed_action_id, default: 0, store: true
      end

      def save_user_settings(settings)
        @connection.safe_post(GameManager.url(@game_data, '/user_settings'), settings)

        @game_data['user_settings'] ||= {}
        @game_data['user_settings'].merge!(settings)
      end

      def participant?
        return @participant if defined?(@participant)

        @participant = (@game.players.map(&:id) + [@game_data['user']['id']]).include?(@user&.dig('id'))
      end

      def check_consent(entity, consenters, click, deal: nil)
        consenters = Array(consenters).uniq
        names = consenters.map(&:name).sort.join(', ')
        consenters_str = consenters.size > 1 ? "one of #{names}" : names

        log_message = "• confirmed receiving consent from #{consenters_str}"
        log_message += " to #{deal}" if deal

        log_and_click = lambda do
          process_action(Engine::Action::Log.new(entity.player, message: log_message))
          click.call
        end

        opts = {
          color: :yellow,
          click: log_and_click,
          message: "Click confirm if #{consenters_str} has already consented to #{deal || 'this action'}.",
        }
        store(:confirm_opts, opts, skip: false)
      end

      def valid_actor?(action)
        @valid_actors = @game.valid_actors(action)
        @valid_actors.any? { |actor| actor.id == @user['id'] }
      end

      def hotseat?
        @game_data[:mode] == :hotseat
      end

      def process_action(action)
        if @game.exception
          msg = 'This game is broken and cannot accept any new actions. If '\
                'this issue has not already been reported, please follow the '\
                'instructions at the top of the page to report it.'
          return store(:flash_opts, msg)
        end

        if Lib::Params['action']
          return store(:flash_opts, 'You cannot make changes while browsing history.
            Press >| to navigate to the current game action.')
        end

        if action.type == 'undo' && undo_crosses_revealed_bid?(action.action_id)
          return store(:flash_opts, 'Cannot undo a revealed auction')
        end

        if !hotseat? &&
           !action.free? &&
           participant? &&
           !valid_actor?(action)
          if Lib::Storage[@game.id]&.dig('master_mode')
            action.user = @user['id']
          else
            msg =
              if @game.active_players_id.include?(@user['id'])
                unless @valid_actors.empty?
                  "Only #{@valid_actors.map(&:name).join(' and ')} "\
                    'may perform that action. Turn on master mode under the Tools '\
                    'menu to act for others.'
                end
              else
                'Not your turn. Turn on master mode under the Tools menu to act '\
                  'for others.'
              end
            return store(:flash_opts, msg)
          end
        end

        # The local history has placeholders for the other players' unrevealed bids.
        if action.type == 'blind_bid' && !@game_data.dig('settings', 'pin') && !hotseat? && participant?
          return submit_sealed_bid(action)
        end

        game = @game.process_action(action, add_auto_actions: true).maybe_raise!

        action.to_h['user'] = @user['id'] if !hotseat? && participant?
        @game_data[:actions] << action.to_h
        store(:game_data, @game_data, skip: true)

        if game.finished
          @game_data[:result] = game.result
          @game_data[:manually_ended] = game.manually_ended
          @game_data[:status] = 'finished'
          @game_data[:game_end_reason] = game.game_end_reason
        else
          @game_data[:result] = {}
          @game_data[:status] = 'active'
          @game_data[:manually_ended] = nil
          @game_data[:game_end_reason] = nil
        end

        if hotseat?
          @game_data[:turn] = game.turn
          @game_data[:round] = game.round.name
          @game_data[:acting] = game.active_players_id
          @game_data[:updated_at] = Time.now.to_i
          Lib::Storage[@game_data[:id]] = @game_data
        elsif participant?
          json = action.to_h
          if @game_data&.dig('settings', 'pin')
            meta = {
              game_result: @game_data[:result],
              game_status: @game_data[:status],
              manually_ended: @game_data[:manually_ended],
              active_players: game.active_players_id,
              turn: game.turn,
              round: game.round.name,
              game_end_reason: @game_data[:game_end_reason],
            }
            json['meta'] = meta
          end
          @connection.post(GameManager.url(@game_data, '/action'), json) do |data|
            if (error = data['error'])
              store(:flash_opts, "The server did not accept this action due to: #{error}... refreshing.")
              `setTimeout(function() { location.reload() }, 5000)`
            elsif (saved = data['action'])
              apply_saved_action_timestamps!(action, saved)
              if store['game'].equal?(game)
                GameManager.confirm_action(self, saved['id']) if saved['id'] == action.id
                store(:game, game)
              end
            end
          end
        else
          store(
            :flash_opts,
            'You are not in this game. Moves are temporary. You can clone this game in the tools tab.',
            skip: true,
          )
        end

        clear_ui_state
        store(:game, game)
      rescue StandardError => e
        LOGGER.error(e)
        clear_ui_state
        store(:flash_opts, e.message)
        `setTimeout(function() { self['$store']('game', Opal.nil) }, 10)`
      end

      def undo_crosses_revealed_bid?(action_id = nil)
        return false if hotseat? || @game_data.dig('settings', 'pin')

        target_id = action_id || (@game.last_game_action_id - 1)
        @game_data[:actions].reverse_each do |action|
          break if action['id'] <= target_id
          return true if action['type'] == 'blind_bid' && action['reveals']
        end
        false
      end

      def submit_sealed_bid(action)
        @connection.safe_post(GameManager.url(@game_data, '/action'), action.to_h) do |data|
          game = store['game']
          next unless GameManager.game_snapshot_for?(game, data, after: store['confirmed_action_id'].to_i)

          clear_ui_state
          store(:confirmed_action_id, GameManager.last_action_id(data), skip: true)
          store(:game_data, data, skip: true)
          store(:game, game.clone(data['actions']))
        end
      end

      def apply_saved_action_timestamps!(action, saved)
        action.created_at = saved['created_at']
        action.to_h['created_at'] = saved['created_at']
        saved_auto_actions = saved['auto_actions'] || []
        action.auto_actions.each_with_index do |auto_action, index|
          next unless (saved_auto = saved_auto_actions[index])

          auto_action.created_at = saved_auto['created_at']
          auto_action.to_h['created_at'] = saved_auto['created_at']
        end
      end

      def clear_ui_state
        store(:selected_company, nil, skip: true)
        store(:selected_combos, [], skip: true)
        store(:selected_corporation, nil, skip: true)
        store(:tile_selector, nil, skip: true)
        store(:selected_action_id, nil, skip: true)
        store(:show_hand, false, skip: true)
      end

      def history_link(text, title, action_id = nil, style_extra = {}, as_button = false, hotkey = nil)
        route = Lib::Params.add(@app_route, 'action', action_id)

        click = lambda do
          store(:round_history, @game.round_history, skip: true) unless @round_history
          store(:round_history, nil, skip: true) unless action_id
          store(:app_route, route)
          clear_ui_state
        end

        props = {
          href: route,
          click: click,
          title: "#{title}#{' – hotkey: ' + hotkey if hotkey}",
          children: text,
          style: {
            margin: '0',
            textDecoration: 'none',
            **style_extra,
          },
          class: "#hist_#{hotkey}",
        }
        props[:class] += '.button_link' if as_button

        h(Link, props)
      end
    end
  end
end
