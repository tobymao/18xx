# frozen_string_literal: true

require_relative '../../../round/choices'

module Engine
  module Game
    module G1892CT
      module Round
        class Loan < Engine::Round::Choices
          def self.short_name
            'LR'
          end

          def name
            'Loan Round'
          end

          def select_entities
            @game.players.reject(&:bankrupt)
          end

          def show_in_history?
            true
          end

          def g1892ct_view
            :loan_round
          end
        end
      end
    end
  end
end
