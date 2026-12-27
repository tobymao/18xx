# frozen_string_literal: true

module View
  module Game
    module AutoRouterControl
      def self.included(base)
        base.needs :autorouter, store: true, default: nil
        base.needs :autorouter_running, store: true, default: false
        base.needs :autofilled_routes, store: true, default: []
      end

      def autofilled_route?(route)
        @autofilled_routes.any? { |r| r.equal?(route) }
      end

      def mark_autofilled_route(route)
        store(:autofilled_routes, @autofilled_routes + [route], skip: true) unless autofilled_route?(route)
      end

      def unmark_autofilled_route(route)
        return unless autofilled_route?(route)

        store(:autofilled_routes, @autofilled_routes.reject { |r| r.equal?(route) }, skip: true)
      end

      def clear_autofilled_routes
        store(:autofilled_routes, [], skip: true)
      end

      def stop_autorouter
        @autorouter&.running = false
        store(:autorouter, nil, skip: true)
        store(:autorouter_running, false, skip: true)
      end

      def current_autorouter?(router)
        store[:autorouter].equal?(router)
      end
    end
  end
end
