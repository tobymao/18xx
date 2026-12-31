# frozen_string_literal: true

module Engine
  class Replay
    class Copier
      ITEMS = {
        'train' => :trains,
        'trains' => :trains,
        'exchange' => :trains,
        'base' => :trains,
        'additional_train' => :trains,
        'tile' => :tiles,
        'city' => :cities,
        'shares' => :shares,
        'swap' => :shares,
      }.freeze

      def initialize(old_game, new_game)
        @old_game = old_game
        @new_game = new_game
        @used = []
      end

      def copy(action)
        action = with_matching_items(action.except('id', 'created_at', 'auto_actions'))
        action['type'] == 'run_routes' ? with_new_revenue(action) : action
      end

      private

      def with_matching_items(value, type = nil)
        case value
        when Hash then value.to_h { |key, item| [key, with_matching_items(item, ITEMS[key])] }
        when Array then value.map { |item| with_matching_items(item, type) }
        else type ? matching_id(value, type) : value
        end
      end

      def matching_id(id, type)
        original = describe(@old_game, @old_game.public_send(type).find { |item| item.id == id })
        matches = @new_game.public_send(type).select { |item| describe(@new_game, item) == original }.map(&:id) - @used
        @used << (matches.include?(id) ? id : matches.first || id)
        @used.last
      end

      def describe(game, item)
        case item
        when Tile then item.name
        when Part::City then [item.hex&.id, item.tile.cities.one? || [item.tile.name, item.tile.rotation, item.index]]
        when Train then [item.name, item.owner&.name, game.depot.depot_trains.include?(item)]
        when Share then [item.corporation.id, item.percent, item.president, item.owner&.name]
        end
      end

      def with_new_revenue(action)
        routes = action['routes'].map { |route| route.except('revenue', 'revenue_str', 'subsidy') }
        action = action.merge('routes' => routes)
        run = Action::Base.action_from_h(action, @new_game)
        action.merge(
          'extra_revenue' => @new_game.extra_revenue(run.entity, run.routes),
          'subsidy' => @new_game.routes_subsidy(run.routes),
        )
      end
    end
  end
end
