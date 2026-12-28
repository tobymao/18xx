# frozen_string_literal: true

module View
  module Game
    module AutoRouterControl
      def self.included(base)
        base.needs :autorouter, store: true, default: nil
        base.needs :autorouter_running, store: true, default: false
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
