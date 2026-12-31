# frozen_string_literal: true

require_relative 'replay/copier'
require_relative 'replay/line'
require_relative 'replay/summary'

module Engine
  class Replay
    NOT_MOVES = %w[message log].freeze

    def initialize(game)
      @game = game
      @current = moves_in_effect(game.raw_actions)
    end

    def moves
      @moves ||= went_further_before? && every_later_move_works? ? @new_line.moves.drop(@redone.size).map(&:action) : []
    end

    def actions(replayed_by: nil)
      return [] if moves.empty?

      id = @game.current_action_id
      [log_action(replayed_by), *moves].map { |action| action.merge('id' => id += 1) }
    end

    private

    def went_further_before?
      undos.reverse.any? do |undo|
        @undo = undo
        split_moves
        next if @redone.empty? || turns_in(@later) < turns_in(@redone)

        play_to_same_place
        !@later.empty? || @old_line.turns > @new_line.turns
      end
    end

    def every_later_move_works?
      return false if @later.empty?

      @summary = Summary.new(@old_line.moves.dup, @new_line.moves.dup)
      waiting_players_programs.each { |program| @new_line.play(program.action, add_auto_actions: true) }
      @later.all? { |action| works_the_same?(action) }
    end

    def undos
      actions = without_messages(@game.raw_actions)
      actions.each_cons(2).filter_map do |(previous, action)|
        action if action['type'] == 'undo' && !%w[undo redo].include?(previous['type'])
      end
    end

    def split_moves
      @shared, @redone = @current.partition { |action| action['id'] < @undo['id'] }
      before_undo = @game.raw_actions.take_while { |action| action['id'] < @undo['id'] }
      @later = moves_in_effect(before_undo).drop(@shared.size)
    end

    def moves_in_effect(actions)
      without_messages(@game.class.filtered_actions(actions).first.compact)
    end

    def without_messages(actions)
      actions.reject { |action| NOT_MOVES.include?(action['type']) }
    end

    def turns_in(actions)
      actions = actions.reject { |action| action['entity_type'] == 'company' }
      actions.chunk_while { |action, following| action['entity'] == following['entity'] }.count
    end

    def play_to_same_place
      @old_line = Line.new(@game.clone(@shared))
      @new_line = Line.new(@game.clone(@shared))
      @redone.each { |action| @new_line.play(action) }
      @old_line.play(@later.shift) until @later.empty? || @old_line.position == @new_line.position
    end

    def waiting_players_programs
      players = @new_line.moves.map(&:player)
      @old_line.moves.select { |move| move.program? && !players.include?(move.player) }
    end

    def works_the_same?(action)
      copy = Copier.new(@old_line.game, @new_line.game).copy(action)
      @old_line.offer(action) == @new_line.offer(copy) &&
        @old_line.play(action).same_as?(@new_line.play(copy, add_auto_actions: true)) &&
        !@old_line.game.exception && !@new_line.game.exception
    rescue StandardError
      false
    end

    def log_action(replayed_by)
      undone_by = @undo['user'] || @new_line.moves.first.player
      replayer = @game.player_by_id(replayed_by || undone_by)&.name || 'Owner'
      {
        'type' => 'log',
        'entity' => @game.player_by_id(undone_by)&.id,
        'entity_type' => 'player',
        'user' => undone_by,
        'message' => "#{@summary} #{replayer} replayed the #{moves.one? ? 'move' : "#{moves.size} moves"} that followed.",
      }.compact
    end
  end
end
