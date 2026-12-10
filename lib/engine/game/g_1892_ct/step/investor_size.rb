# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1892CT
      module Step
        class InvestorSize < Engine::Step::Base
          ACTIONS = %w[choose].freeze

          def description
            'Choose Investor Private Size'
          end

          def active?
            !!corporation
          end

          def corporation
            @game.pending_investor_corporation
          end

          def current_entity
            corporation&.owner
          end

          def active_entities
            [current_entity].compact
          end

          def actions(entity)
            return [] unless entity == current_entity

            ACTIONS
          end

          def choice_name
            "Investor Private for #{corporation.name}"
          end

          def choices
            @game.investor_share_options(corporation).to_h { |num_shares| [num_shares.to_s, choice_label(num_shares)] }
          end

          def choice_label(num_shares)
            return 'No Investor' if num_shares.zero?

            num_shares == 1 ? '1 Share' : "#{num_shares} Shares"
          end

          def process_choose(action)
            num_shares = action.choice.to_i
            unless @game.investor_share_options(corporation).include?(num_shares)
              raise GameError, "Invalid Investor Private size: #{action.choice}"
            end

            @game.start_investor!(corporation, num_shares)
          end
        end
      end
    end
  end
end
