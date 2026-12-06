# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G1862UsaCanada
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def get_par_prices(entity, corporation)
            nhsc = @game.company_by_id('NHSC')
            return super if corporation&.id != 'NYH' || !nhsc || nhsc.closed?

            @game.stock_market.par_prices.select { |p| p.price == 100 && entity.cash >= p.price * 3 }
          end

          def can_sell?(entity, bundle)
            return false if director_bond_blocks_sale?(entity, bundle)

            super
          end

          def process_buy_shares(action)
            super
            collect_monopoly_fee(action.entity, action.bundle)
          end

          def can_buy_any_from_ipo?(entity)
            @game.corporations.any? do |corporation|
              corporation.ipoed && can_buy_shares?(entity, corporation.ipo_shares)
            end
          end

          def can_ipo_any?(entity)
            !bought? && @game.corporations.any? do |corporation|
              @game.can_par?(corporation, entity) && can_buy?(entity, corporation.ipo_shares.first&.to_bundle)
            end
          end

          private

          def director_bond_blocks_sale?(entity, bundle)
            bundle.corporation.president?(entity) && @game.bond?(bundle.corporation)
          end

          def collect_monopoly_fee(player, bundle)
            corporation = bundle.corporation
            held_pct    = player.percent_of(corporation)
            threshold   = @game.monopoly_threshold
            return unless held_pct > threshold

            prev_pct    = held_pct - bundle.percent
            over_now    = [held_pct - threshold, 0].max / 10
            over_before = [prev_pct - threshold, 0].max / 10
            newly_over  = [over_now - over_before, 0].max
            return if newly_over.zero?

            fee = newly_over * @game.monopoly_fee(bundle.shares.first)
            return if fee.zero?

            player.spend(fee, @game.bank)
            @game.log << "#{player.name} pays #{@game.format_currency(fee)} monopoly fee " \
                         "(#{held_pct}% of #{corporation.name} exceeds #{threshold}%)"
          end
        end
      end
    end
  end
end
