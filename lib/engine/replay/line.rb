# frozen_string_literal: true

module Engine
  class Replay
    class Line
      MASTER_MODE = ' via Master Mode by: '

      Move = Struct.new(:action, :entity, :player, :position, :log, :payments) do
        def program?
          Step::Program::ACTIONS.include?(action['type'])
        end

        def same_as?(other)
          [player, position, log, payments] == [other.player, other.position, other.log, other.payments]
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
        move = Move.new(action, entity, entity.player&.id, position)
        @places << place unless move.program?
        log_size = @game.log.size
        cash_before = cash
        @game.process_action(action, **)
        move.log = @game.log.drop(log_size).map { |entry| text(entry.message) }.reject { |line| line.include?(MASTER_MODE) }
        move.payments = cash.to_h { |id, amount| [id, amount - cash_before[id].to_i] }.reject { |_, amount| amount.zero? }
        move.action = action.except('auto_actions').merge(@game.raw_actions.last.to_h)
        @moves << move
        move
      end

      def position
        [turns, place.drop(1), @places.count(place)]
      end

      def turns
        [*@places, place].map(&:first).uniq.size
      end

      def offer(action)
        return action['subsidy'].to_i if action['type'] == 'run_routes'

        action = Action::Base.action_from_h(action, @game)
        step = @game.round.step_for(action.entity, action.type)
        case action
        when Action::PlaceToken then step.token_cost_override(action.entity, action.city, action.slot, action.token)
        when Action::HexToken then step.token_cost_override(action.entity, action.hex, nil, action.token)
        when Action::BuyShares then share_price(step, action.bundle)
        when Action::SpecialBuy then step.buyable_items(action.entity).include?(action.item)
        end
      end

      private

      def place
        round = @game.round
        [@game.turn_start_action_id, *@game.turn_round_num, round.class, round.active_step.class, round.current_entity&.id]
      end

      def cash
        (@game.players + @game.corporations + @game.minors).to_h { |entity| [entity.id, entity.cash] }
      end

      def share_price(step, bundle)
        price = step.modify_purchase_price(bundle) if step.respond_to?(:modify_purchase_price)
        bundle.share_price ? [price, bundle.corporation.share_price&.id] : price
      end

      def text(message)
        message.is_a?(Action::Message) ? message.message : message
      end
    end
  end
end
