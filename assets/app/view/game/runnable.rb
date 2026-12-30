# frozen_string_literal: true

require 'view/game/auto_router_control'

module View
  module Game
    module Runnable
      def self.included(base)
        base.include(AutoRouterControl)
        base.needs :game, store: true, default: nil
        base.needs :selected_route, store: true, default: nil
      end

      def disambiguate_node(nodes)
        return unless editing_route?

        stop_autorouter
        @selected_route.disambiguate_node(nodes)
        store(:selected_route, @selected_route)
      end

      def touch_node(node)
        return unless editing_route?

        stop_autorouter
        @selected_route.touch_node(node)
        store(:selected_route, @selected_route)
      end

      private

      def editing_route?
        @selected_route && @game.active_step&.current_actions&.include?('run_routes')
      end
    end
  end
end
