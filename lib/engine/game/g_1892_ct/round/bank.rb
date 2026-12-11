# frozen_string_literal: true

require_relative '../../../round/base'

module Engine
  module Game
    module G1892CT
      module Round
        class Bank < Engine::Round::Base
          def self.short_name
            'BR'
          end

          def name
            'Bank Round'
          end

          def select_entities
            @game.players.reject(&:bankrupt)
          end

          def setup
            @steps.find { |step| step.is_a?(G1892CT::Step::CollectInterest) }.collect_interest!
          end

          def show_in_history?
            true
          end

          def g1892ct_view
            :bank_round
          end
        end
      end
    end
  end
end
