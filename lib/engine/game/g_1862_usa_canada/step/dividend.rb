# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G1862UsaCanada
      module Step
        class Dividend < Engine::Step::Dividend
          def process_dividend(action)
            entity = action.entity
            first_time = entity.operating_history.none? { |_, info| info.dividend.kind.to_sym == :payout }
            @game.activate_new_bonuses!(entity, routes)
            @game.check_golden_spike!(entity, routes)
            super
            @game.on_first_payout!(entity) if first_time && action.kind.to_sym == :payout
          end

          def dividends_for_entity(entity, holder, per_share)
            holder.shares_of(entity).sum { |share| (share.num_shares(ceil: false) * per_share).ceil }
          end

          def corporation_dividends(entity, per_share)
            return 0 if per_share.zero? || entity.shares_of(entity).empty?

            other_holders = entity.share_holders.keys.reject { |holder| holder == entity }
            (per_share * entity.total_shares).round -
              other_holders.sum { |holder| dividends_for_entity(entity, holder, per_share) }
          end
        end
      end
    end
  end
end
