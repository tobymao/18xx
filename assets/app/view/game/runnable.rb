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
        current_actions = @game.active_step.current_actions

        return if !current_actions.include?('run_routes') || !@selected_route

        stop_autorouter
        @selected_route.disambiguate_node(nodes)
        store(:selected_route, @selected_route)
      end

      def touch_node(node)
        current_actions = @game.active_step.current_actions

        return if !current_actions.include?('run_routes') || !@selected_route

        stop_autorouter
        @selected_route.touch_node(node)
        store(:selected_route, @selected_route)
      end

      def touch_nodes(nodes)
        current_actions = @game.active_step.current_actions

        return if !current_actions.include?('run_routes') || !@selected_route

        stop_autorouter
        @selected_route.touch_nodes(nodes)
        store(:selected_route, @selected_route)
      end
    end
  end
end
