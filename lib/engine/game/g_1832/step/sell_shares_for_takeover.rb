# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G1832
      module Step
        class SellSharesForTakeover < Engine::Step::Base
          ACTIONS = %w[sell_shares].freeze

          def actions(entity)
            return [] unless (pending = @round.pending_takeover)
            return [] unless entity == pending[:buyer].owner
            return [] if pending[:buyer].cash + entity.cash >= @game.takeover_cost(pending[:target])

            ACTIONS
          end

          def description
            'Sell Shares to Fund Takeover'
          end

          def active_entities
            pending = @round.pending_takeover
            return [] unless pending

            [pending[:buyer].owner]
          end

          def can_sell?(entity, bundle)
            return false unless (pending = @round.pending_takeover)
            return false unless entity == pending[:buyer].owner
            return false if @game.sell_queue.any? { |queued, _| queued.corporation == bundle.corporation }

            @game.takeover_sellable?(pending[:buyer], pending[:target], bundle)
          end

          def process_sell_shares(action)
            raise GameError, "Cannot sell #{action.bundle.corporation.name}" unless can_sell?(action.entity, action.bundle)

            @game.sell_shares_and_change_price(action.bundle)

            pending = @round.pending_takeover
            buyer = pending[:buyer]
            return unless buyer.cash + buyer.owner.cash >= @game.takeover_cost(pending[:target])

            @game.perform_takeover(buyer, pending[:target])
            @round.pending_takeover = nil
            pass!
          end

          def show_other_players?
            true
          end
        end
      end
    end
  end
end
