# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G18Mag
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def can_buy?(entity, bundle)
            return false if bundle.corporation == @game.ciwl && bundle.presidents_share

            super
          end

          def can_buy_any?(entity)
            super || @game.share_pool.shares_of(@game.ciwl).any? { |share| ciwl_president_swap(entity, share) }
          end

          def swap_buy(player, _corporation, share)
            ciwl_president_swap(player, share)
          end

          private

          def ciwl_president_swap(player, share)
            return unless share.president
            return unless @game.share_pool.shares_of(@game.ciwl) == [share]
            return if bought? || @round.players_sold[player][@game.ciwl]

            swap_share = player.shares_of(@game.ciwl).first
            return unless swap_share
            return unless player.cash >= share.price - swap_share.price

            swap_share
          end
        end
      end
    end
  end
end
