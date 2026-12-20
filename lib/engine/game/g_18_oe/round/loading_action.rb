# frozen_string_literal: true

module Engine
  module Round
    module G18OE
      module LoadingAction
        def process_action(action)
          return super unless @game.loading

          previous = @game.loading_action
          @game.loading_action = action
          begin
            super
          ensure
            @game.loading_action = previous
          end
        end

        def after_process_before_skip(action)
          @game.loading_action = nil if @game.loading
          super
        end
      end
    end
  end
end
