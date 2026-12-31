# frozen_string_literal: true

module Engine
  class Replay
    class Summary
      MAX_LINES = 2

      def initialize(old_moves, new_moves)
        @moves = old_moves + new_moves
        @old_log = old_moves.flat_map(&:log)
        @new_log = new_moves.flat_map(&:log)
      end

      def to_s
        shared = @old_log & @new_log
        names = @moves.reject { |move| (move.log - shared).empty? }.map { |move| move.entity.name }.uniq.join(', ')
        return 'undid moves and played the same ones again.' if names.empty?

        ["undid moves and changed what #{names} did.", *lines('Before', @old_log - shared), *lines('Now', @new_log - shared)]
          .join(' ')
      end

      private

      def lines(label, log)
        return if log.empty?

        more = "; and #{log.size - MAX_LINES} more" if log.size > MAX_LINES
        "#{label}: #{log.take(MAX_LINES).join('; ')}#{more}."
      end
    end
  end
end
