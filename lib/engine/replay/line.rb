# frozen_string_literal: true

module Engine
  class Replay
    class Line
      Move = Struct.new(:action, :entity, :position, :price, :log) do
        def program?
          Step::Program::ACTIONS.include?(action['type'])
        end

        def same_as?(other)
          [position, price, log] == [other.position, other.price, other.log]
        end
      end

      attr_reader :game, :moves

      def initialize(game)
        @game = game
        @moves = []
        @places = []
      end

      def play(action, **)
        entity = @game.get(action['entity_type'], action['entity'])
        move = Move.new(action, entity, position, current_price(action))
        @places << place unless move.program?
        log_size = @game.log.size
        @game.process_action(action, **)
        move.log = @game.log.drop(log_size).map { |entry| text(entry.message) }
        move.action = action.merge(@game.raw_actions.last.to_h)
        @moves << move
        move
      end

      def position
        [turns, place.drop(1), @places.count(place)]
      end

      def turns
        [*@places, place].map(&:first).uniq.size
      end

      private

      def place
        round = @game.round
        [@game.turn_start_action_id, *@game.turn_round_num, round.class, round.active_step.class, round.current_entity&.id]
      end

      def current_price(action)
        return action['subsidy'].to_i if action['type'] == 'run_routes'
        return @game.share_by_id(action['shares'].first).corporation.share_price&.id if action['shares'] && action['share_price']
        return unless action['cost']

        token = Action::Base.action_from_h(action, @game)
        place = action['city'] ? token.city : token.hex
        @game.round.step_for(token.entity, token.type).token_cost_override(token.entity, place, action['slot'], token.token)
      end

      def text(message)
        message.is_a?(Action::Message) ? message.message : message
      end
    end
  end
end
