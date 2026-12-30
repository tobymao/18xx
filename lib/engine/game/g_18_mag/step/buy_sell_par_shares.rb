# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G18Mag
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def can_buy?(entity, bundle)
            return false if ciwl_presidents_share?(bundle)

            super
          end

          def can_buy_any?(entity)
            return true if super

            share = @game.ciwl && @game.share_pool.shares_of(@game.ciwl).first
            !ciwl_president_swap(entity, share).nil?
          end

          def swap_buy(player, corporation, share)
            ciwl_president_swap(player, share) if share.corporation == corporation
          end

          private

          def ciwl_presidents_share?(bundle)
            bundle && bundle.corporation == @game.ciwl && bundle.presidents_share &&
              bundle.owner == @game.share_pool
          end

          def ciwl_president_swap(player, share)
            return unless share
            return unless ciwl_presidents_share?(share.to_bundle)
            return unless @game.share_pool.shares_of(share.corporation).one?
            return if bought? || @round.players_sold[player][share.corporation]

            shares = player.shares_of(share.corporation)
            return unless shares.one?

            swap_share = shares.first
            return unless swap_share.percent == share.corporation.share_percent
            return unless player.cash >= share.price - swap_share.price

            swap_share
          end
        end
      end
    end
  end
end
