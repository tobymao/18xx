# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G1849
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def setup
            super
            @game.old_operating_order = @game.corporations.sort
          end

          def process_par(action)
            super

            @log << "#{action.entity.name} may buy up to two additional shares."
          end

          def process_sell_shares(action)
            price_before = action.bundle.shares.first.price
            super
            return unless price_before != action.bundle.shares.first.price

            @game.moved_this_turn << action.bundle.corporation
            @game.reorder_corps
          end

          def pass!
            @passed = true
            if @round.current_actions.empty?
              @round.pass_order |= [current_entity]
              current_entity.pass!
            else
              @round.pass_order.delete(current_entity)
              current_entity.unpass!
            end
            @game.old_operating_order = @game.corporations.sort
          end

          def get_par_prices(entity, _corp)
            @game.par_prices.select { |p| p.price * 2 <= entity.cash }
          end

          def can_buy?(entity, bundle)
            super && @game.last_cert_last?(bundle)
          end

          def can_buy_any_from_ipo?(entity)
            @game.corporations.any? { |c| c.ipoed && can_buy?(entity, c.shares.min_by(&:percent)&.to_bundle) }
          end

          def can_buy_multiple?(entity, corp, _owner)
            super || (corp.owner == entity && just_parred(corp) && num_shares_bought(corp) < 2)
          end

          def just_parred(corporation)
            @round.current_actions.any? { |x| x.is_a?(Action::Par) && x.corporation == corporation }
          end

          def num_shares_bought(corporation)
            @round.current_actions.count { |x| x.is_a?(Action::BuyShares) && x.bundle.corporation == corporation }
          end

          def can_buy_after_selling?(entity, share)
            corporation = share.corporation
            return false unless share.buyable
            return false if did_sell?(corporation, entity)
            return false unless corporation.holding_ok?(entity, share.percent)

            sales = @game.corporations.filter_map do |other|
              next if other == corporation

              @game.sellable_bundles(entity, other).max_by(&:price)
            end
            return false if sales.empty?
            return false if sales.all?(&:partial?) && @game.num_certs(entity) >= @game.cert_limit(entity)

            available_cash(entity) + sales.sum(&:price) >= share.price
          end

          def should_stop_applying_program(entity, program, share_to_buy)
            return super if share_to_buy&.last_cert

            @game.corporations.each do |corporation|
              next unless corporation.ipoed

              share = corporation.ipo_shares.find(&:last_cert) ||
                      @game.share_pool.shares_of(corporation).find(&:last_cert)
              next unless share
              next unless @game.last_cert_last?(share)

              source = share.owner == @game.share_pool ? 'bank pool' : 'treasury'
              if can_buy?(entity, share.to_bundle)
                return "20% double cert for #{corporation.name} is currently available from the #{source}"
              end

              if can_buy_after_selling?(entity, share)
                return "You can sell shares to buy the 20% double cert for #{corporation.name} from the #{source}"
              end

              # Selling into the pool prevents the next player from buying its last certificate.
              next unless share.owner == @game.share_pool
              next unless can_sell_any_bundles(entity, corporation)

              return "You can sell #{corporation.name} to block the 20% double cert in the bank pool"
            end
            super
          end
        end
      end
    end
  end
end
