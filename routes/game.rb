# frozen_string_literal: true

class Api
  hash_routes :api do |hr|
    hr.on 'game' do |r|
      # '/api/game/<game_id>/*'
      r.on Integer do |id|
        halt(404, 'Game does not exist') unless (game = Game[id])

        # '/api/game/<game_id>/'
        r.is do
          game_data = game.to_h(include_actions: true, logged_in_user_id: user&.id, admin: user&.admin? || false)

          game_data
        end

        # POST '/api/game/<game_id>'
        r.post do
          not_authorized! unless user
          block_if_email_conflict!(user)

          # POST '/api/game/<game_id>/join'
          r.is 'join' do
            with_unstarted_game(game, 'Cannot join because game has started') do
              halt(400, 'Cannot join game because it is full') if game.players.size >= game.max_players
              GameUser.create(game: game, user: user)
              game.players(reload: true)
            end

            type =
              case game.players.size
              when game.max_players then 'Game Full'
              when game.min_players then 'Minimum player count reached'
              end
            publish_turn([game.user_id], game, base_url, type, true) if type

            game.to_h
          end

          # POST '/api/game/<game_id>/leave'
          r.is 'leave' do
            with_unstarted_game(game, 'Cannot leave because game has started') do
              halt(400, 'You are not in the game') if game.players.none? { |u| u.id == user.id }
              game.remove_player(user)
            end
            game.to_h
          end

          # POST '/api/game/<game_id>/user_settings'
          r.is 'user_settings' do
            game.update_player_settings(user.id, r.params)
            game.save
            game.to_h
          end

          users = game.ordered_players
          not_authorized! if users.none? { |u| u.id == user.id } && game.user_id != user.id

          # POST '/api/game/<game_id>/action'
          r.is 'action' do
            halt(400, 'Archived games cannot be changed.') if game.status == 'archived'
            # An unstarted game can only be started by its owner via /start. Without
            # this, any joined player could start it (and flip status to 'active')
            # just by posting an action such as a chat message.
            halt(400, 'Game has not started') if game.status == 'new'

            # A message's entity must be the sender's own id; only the game owner
            # may act for others (hotseat / master mode).
            if r.params['type'] == 'message' &&
               r.params['entity'].to_i != user.id &&
               game.user_id != user.id
              halt(403, 'You can only send messages as yourself')
            end

            acting, action, response_action = nil

            DB.with_advisory_lock(:action_lock, game.id) do
              if game.settings['pin']
                action_id = r.params['id']
                meta = r.params['meta']
                halt(400, 'Game missing metadata') unless meta
                halt(400, 'Game out of sync') unless actions_h(game).size + 1 == action_id

                action = Action.create(
                  game: game,
                  user: user,
                  action_id: action_id,
                  action: with_received_time(r.params.except('sealed', 'reveals')),
                ).to_h
                response_action = action
                if action['type'] == 'message'
                  action = action.dup
                  action.delete('id')
                end

                active_players = meta['active_players']
                acting = users.select { |u| active_players.include?(u.id) || active_players.include?(u.name) }

                game.round = meta['round']
                game.turn = meta['turn']
                game.acting = acting.map(&:id)
                acting.delete(user)

                if game.status != 'finished' && meta['game_status'] == 'finished'
                  meta['finished_at'] = Time.now
                  meta['manually_ended'] = true unless meta.key?('manually_ended')

                  # If the game_result keys are not user ids, fix them up here
                  if meta['game_result'].keys.any? { |key| key.to_i.to_s != key }
                    meta['game_result'].transform_keys! { |name| game.players.find { |p| p.name == name }.id.to_s }
                  end
                else
                  meta['finished_at'] = nil
                  meta['manually_ended'] = nil
                end

                game.result = meta['game_result']
                game.status = meta['game_status']
                game.finished_at = meta['finished_at']
                game.manually_ended = meta['manually_ended']

                game.save
              else
                history = actions_h(game)
                engine = Engine::Game.load(game, actions: history)
                prev = game.acting_users(engine, users)
                r.params['user'] = user.id
                engine, action = process_game_action(engine, with_received_time(r.params), history)

                action = DB.transaction do
                  reveal_bids(game, history) if action['reveals']
                  Action.create(
                    game: game,
                    user: user,
                    action_id: action['id'],
                    action: action,
                  ).to_h
                end
                response_action = action

                acting = set_game_state(game, engine, users) - prev
              end
            end

            other_users = users.reject { |u| u.id == user&.id }
            type, user_ids, force =
              if action['type'] == 'message'
                pinged = if action['message'].include?('@all')
                           other_users
                         else
                           other_users.select do |u|
                             action['message'].include?("@#{u.name}")
                           end
                         end
                ['Received Message', pinged.map(&:id), false]
              elsif game.status == 'finished'
                ['Game Finished', users.map(&:id), true]
              else
                ['Your Turn', acting.map(&:id), false]
              end

            publish_turn(user_ids, game, base_url, type, force) unless user_ids.empty?
            publish_game_action(game, action, user, response_action)
          end

          not_authorized! unless game.user_id == user.id

          with_unstarted_game(game, 'Game has already started') do
            # POST '/api/game/<game_id>/delete
            r.is 'delete' do
              game_h = game.to_h.merge(deleted: true)
              game.destroy
              game_h
            end

            # POST '/api/game/<game_id>/start
            r.is 'start' do
              engine = Engine::Game.load(game, actions: [])
              halt(400, 'Player count not supported') unless game.players.size.between?(*engine.class::PLAYER_RANGE)

              acting = set_game_state(game, engine, game.ordered_players)
              publish_turn(acting.map(&:id), game, base_url, 'Your turn', false)

              game.to_h
            end

            # POST '/api/game/<game_id>/kick
            r.is 'kick' do
              game.remove_player(r.params['id'])

              game.to_h
            end

            # POST '/api/game/<game_id>/player_order
            r.is 'player_order' do
              game.settings['player_order'] = r.params['player_order']
              game.save

              game.to_h
            end
          end
        end
      end

      r.get do
        params = Rack::Utils.parse_query(r.query_string)
        { games: Game.home_games(user, **params) }
      end

      # POST '/api/game[/*]'
      r.post do
        not_authorized! unless user
        block_if_email_conflict!(user)

        # POST '/api/game'
        r.is do
          title = r.params['title']
          halt(400, 'Invalid title') unless (meta = Engine::GAME_META_BY_TITLE[title])

          min_players = r.params['min_players'].to_i
          max_players = r.params['max_players'].to_i
          range = meta::PLAYER_RANGE
          valid_counts = range.first <= min_players && min_players <= max_players && max_players <= range.last
          halt(400, 'Invalid player count') unless valid_counts

          seed = r.params['seed']
          if seed
            seed = Integer(seed, exception: false)
            halt(400, 'Invalid seed') unless seed
          end

          params = {
            user: user,
            description: r.params['description'],
            min_players: min_players,
            max_players: max_players,
            settings: {
              seed: (seed || Random.new_seed) % (2**31),
              player_order: r.params['player_order'],
              unlisted: bool_setting(r.params['unlisted']),
              optional_rules: r.params['optional_rules'],
              auto_routing: r.params['auto_routing'],
              use_engine_v2: r.params['use_engine_v2'],
              is_async: bool_setting(r.params['async']),
            },
            title: title,
            round: 'Unstarted',
          }

          game = Game.create(params)
          GameUser.create(game: game, user: user)
          game.to_h
        end
      end
    end
  end

  def process_game_action(engine, params, history)
    halt(400, 'Cannot undo a revealed auction') if params['type'] == 'undo' && undo_crosses_reveal?(history, params)
    return process_sealed_bid(engine, params) if params['type'] == 'blind_bid'

    engine = engine.process_action(params, validate_auto_actions: true)
    halt(500, "Illegal action: #{engine.exception}") if engine.exception
    [engine, engine.raw_actions.last.to_h]
  end

  def process_sealed_bid(engine, params)
    # Only the server has the amounts needed to resolve a sealed auction.
    engine = engine.process_action(params, add_auto_actions: true)
    halt(500, "Illegal action: #{engine.exception}") if engine.exception

    bidding = engine.active_step&.current_actions&.include?('blind_bid')
    [engine, engine.raw_actions.last.merge(bidding ? 'sealed' : 'reveals' => true)]
  end

  # Undone bids stay sealed.
  def reveal_bids(game, history)
    ids = Engine::Game::Base.filtered_actions(history).first.filter_map { |a| a['id'] if a && a['sealed'] }
    game.actions_dataset.where(action_id: ids).update(action: Sequel.pg_jsonb_op(:action) - 'sealed')
  end

  def publish_game_action(game, action, user, response_action)
    if !game.settings['pin'] && action['type'] == 'blind_bid'
      publish("/game/#{game.id}", id: action['id'], refresh: true)
      game.actions(reload: true)
      game.to_h(include_actions: true, logged_in_user_id: user.id)
    else
      publish("/game/#{game.id}", **action)
      game.to_h.merge(action: response_action)
    end
  end

  def undo_crosses_reveal?(history, action)
    return false unless history.any? { |a| a['type'] == 'blind_bid' && a['reveals'] }

    _, undos = Engine::Game::Base.filtered_actions(history + [action])
    undos.last.any? { |a, _| a['type'] == 'blind_bid' && a['reveals'] }
  end

  def actions_h(game)
    game.actions(reload: true).map(&:to_h)
  end

  def with_received_time(action, now = Time.now.to_i)
    stamped = action.merge('created_at' => now)
    if (auto_actions = stamped['auto_actions'])
      stamped['auto_actions'] = auto_actions.map { |auto_action| with_received_time(auto_action, now) }
    end
    stamped
  end

  def with_unstarted_game(game, started_message)
    DB.with_advisory_lock(:action_lock, game.id) do
      game.refresh
      halt(400, started_message) unless game.status == 'new'

      yield
    end
  end

  def bool_setting(value)
    return if value.nil?

    [true, 'true'].include?(value)
  end

  def set_game_state(game, engine, users)
    acting = game.update_state_from_engine(engine, users)

    if engine.finished
      game.result = engine.result
      game.finished_at = Time.now
      game.manually_ended = engine.manually_ended
      game.status = 'finished'
    else
      game.result = {}
      game.finished_at = nil
      game.manually_ended = nil
      game.status = 'active'
    end

    game.save
    acting
  end

  def publish_turn(user_ids, game, url, type, force)
    return if game.settings['pin']

    MessageBus.publish(
      '/turn',
      user_ids: user_ids,
      game_id: game.id,
      game_url: "#{url}/game/#{game.id}",
      type: type,
      force: force,
    )
  end
end
