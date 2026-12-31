# frozen_string_literal: true

require_relative '../../../step/route'

module Engine
  module Game
    module G18MS
      module Step
        class Route < Engine::Step::Route
          def process_run_routes(action)
            super
            return if @game.optional_rules.include?(:allow_buy_rusting)
            return unless @round.round_num == 2

            action.entity.trains.each do |train|
              train.buyable = false if train.name == "#{@game.turn}+"
            end
          end
        end
      end
    end
  end
end
