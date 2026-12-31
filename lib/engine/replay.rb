# frozen_string_literal: true

module Engine
  class Replay
    LOG_LINES = 3

    def initialize(game)
      @game = game
      @current = line_in_effect(game.raw_actions)
    end

    def moves
      @moves ||= every_later_move_works? ? @new_line.moves.last(@later.size).map(&:action) : []
    end

    def actions(replayed_by: nil)
      return [] if moves.empty?

      id = @game.current_action_id
      [log_action(replayed_by), *moves].map { |action| action.merge('id' => id += 1) }
    end

    private

    def every_later_move_works?
      recent_undos.any? { |undo| went_further_before?(undo) } && @later.all? { |move| works_the_same?(move) }
    end

    def line_in_effect(actions)
      @game.class.filtered_actions(actions).first.compact.reject { |action| action['type'] == 'message' }
    end

    def recent_undos
      actions = @game.raw_actions.reject { |action| action['type'] == 'message' }
      first_undos = actions.each_cons(2).select do |(previous, action)|
        action['type'] == 'undo' && !%w[undo redo].include?(previous['type'])
      end
      first_undos.map(&:last).reverse.take_while { |undo| undo['id'] > @current.size }
    end

    def went_further_before?(undo)
      old = line_in_effect(@game.raw_actions.take_while { |action| action['id'] < undo['id'] })
      shared = @current & old
      @redone = @current - shared
      return false if @redone.empty? || old.size <= @current.size

      @undo = undo
      @old_line = Line.new(@game.clone(shared), old - shared)
      @new_line = Line.new(@game.clone(shared), @redone)
      find_later_moves
      !@later.empty? || @old_line.turns > @new_line.turns
    end

    def find_later_moves
      position = @new_line.position
      start = @old_line.moves.index { |move| move.position == position } || @old_line.moves.size
      @replaced = @old_line.moves.take(start)
      @later = @old_line.moves.drop(start)
      @later = waiting_players_programs + @later unless @later.empty?
    end

    def waiting_players_programs
      players = @new_line.moves.map(&:player_id)
      @replaced.select { |move| move.program? && !players.include?(move.player_id) }
    end

    def works_the_same?(move)
      return false if @old_line.broken? || @new_line.broken?

      again = @new_line.play(@new_line.updated_action(move), add_auto_actions: true)
      !@new_line.broken? && again.same_as?(move)
    rescue StandardError
      false
    end

    def log_action(replayed_by)
      undone_by = @undo['user'] || @new_line.moves.first.player_id
      {
        'type' => 'log',
        'entity' => @game.player_by_id(undone_by)&.id,
        'entity_type' => 'player',
        'user' => undone_by,
        'message' => log_message(replayed_by == undone_by ? nil : replayed_by),
      }.compact
    end

    def log_message(replayed_by)
      redone = @new_line.moves.take(@redone.size)
      before = changed_moves(@replaced, redone)
      now = changed_moves(redone, @replaced)
      names = (before + now).map(&:entity_name).uniq.join(', ')
      presser = " by #{@game.player_by_id(replayed_by)&.name || 'Owner'}" if replayed_by

      [
        "undid moves#{" and changed what #{names} did" unless names.empty?}.",
        *summary('Before', before),
        *summary('Now', now),
        "Later moves replayed#{presser}: #{moves.size}.",
      ].join(' ')
    end

    def changed_moves(moves, others)
      unchanged_logs = [[], *others.map(&:log)]
      moves.reject { |move| unchanged_logs.include?(move.log) }
    end

    def summary(label, moves)
      lines = moves.flat_map(&:log)
      return if lines.empty?

      more = "; and #{lines.size - LOG_LINES} more" if lines.size > LOG_LINES
      "#{label}: #{lines.take(LOG_LINES).join('; ')}#{more}."
    end

    Move = Struct.new(:action, :entity_name, :player_id, :place, :position, :items, :log) do
      def program?
        Step::Program::ACTIONS.include?(action['type'])
      end

      def same_as?(other)
        log == other.log &&
          action['subsidy'].to_i == other.action['subsidy'].to_i &&
          (program? || position == other.position)
      end
    end

    class Line
      ITEMS = { 'train' => :trains, 'tile' => :tiles, 'city' => :cities, 'shares' => :shares }.freeze

      attr_reader :moves

      def initialize(game, actions)
        @game = game
        @moves = []
        actions.each { |action| play(action) }
      end

      def broken?
        !@game.exception.nil?
      end

      def play(action, **)
        entity = @game.get(action['entity_type'], action['entity'])
        move = Move.new(action, entity&.name, entity&.player&.id, place, position, describe_items(action))
        log_size = @game.log.size
        @game.process_action(action, **)
        move.log = @game.log.drop(log_size).map { |entry| log_line(entry.message) }
        move.action = action.merge(@game.raw_actions.last)
        @moves << move
        move
      end

      def position
        [turns, place.drop(1), @moves.count { |move| !move.program? && move.place == place }]
      end

      def turns
        [*@moves.map(&:place), place].map(&:first).uniq.size
      end

      def updated_action(move)
        action = swap_items(move.action.except('id', 'created_at', 'auto_actions'), move.items)
        action['type'] == 'run_routes' ? recalculate_revenue(action) : action
      end

      private

      def place
        round = @game.round
        [@game.turn_start_action_id, *@game.turn_round_num, round.class, round.active_step.class, round.current_entity&.id]
      end

      def log_line(message)
        message.is_a?(Action::Message) ? message.message : message
      end

      def recalculate_revenue(action)
        routes = action['routes'].map { |route| route.except('revenue', 'revenue_str', 'subsidy') }
        action = action.merge('routes' => routes)
        run = Action::Base.action_from_h(action, @game)
        action.merge(
          'extra_revenue' => @game.extra_revenue(run.entity, run.routes),
          'subsidy' => @game.routes_subsidy(run.routes),
        )
      end

      def describe_items(action)
        descriptions = {}
        map_items(action) do |id, items|
          descriptions[id] = describe(items.find { |item| item.id == id })
        end
        descriptions
      end

      def swap_items(action, descriptions)
        used = []
        map_items(action) do |id, items|
          copies = items.select { |item| describe(item) == descriptions[id] }.map(&:id) - used
          used << (copies.include?(id) ? id : copies.first || id)
          used.last
        end
      end

      def map_items(value, type = nil, &block)
        case value
        when Hash then value.to_h { |key, item| [key, map_items(item, ITEMS[key], &block)] }
        when Array then value.map { |item| map_items(item, type, &block) }
        else type && value ? yield(value, @game.public_send(type)) : value
        end
      end

      def describe(item)
        case item
        when Tile then item.name
        when Part::City then [item.hex&.id, item.tile.name, item.index]
        when Train then [item.name, item.owner&.name]
        when Share then [item.corporation.id, item.percent, item.president, item.owner&.name]
        end
      end
    end
  end
end
