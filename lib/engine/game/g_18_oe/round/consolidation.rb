# frozen_string_literal: true

require_relative '../../../round/stock'
require_relative 'loading_action'

module Engine
  module Round
    module G18OE
      class Consolidation < Engine::Round::Stock
        include LoadingAction

        def self.short_name
          'C'
        end

        def name
          'Consolidation Round'
        end

        protected

        def finish_round
          super
          @game.consolidation_round_finished!
        end
      end
    end
  end
end
