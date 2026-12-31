# frozen_string_literal: true

module Engine
  class Replay
    class Summary
      MAX_LINES = 2

      def initialize(before, now)
        @before = changed(before, now)
        @now = changed(now, before)
      end

      def to_s
        names = (@before + @now).map { |move| move.entity.name }.uniq.join(', ')
        changes = " and changed what #{names} did" unless names.empty?
        ["undid moves#{changes}.", *lines('Before', @before), *lines('Now', @now)].join(' ')
      end

      private

      def changed(moves, others)
        unchanged_logs = [[], *others.map(&:log)]
        moves.reject { |move| unchanged_logs.include?(move.log) }
      end

      def lines(label, moves)
        log = moves.flat_map(&:log)
        return if log.empty?

        more = "; and #{log.size - MAX_LINES} more" if log.size > MAX_LINES
        "#{label}: #{log.take(MAX_LINES).join('; ')}#{more}."
      end
    end
  end
end
