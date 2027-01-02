# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G1882
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def can_buy?(entity, bundle)
            return false unless bundle

            if bundle.corporation.id == 'SC' && !bundle.corporation.ipoed
              # SC is ipoed for half price.

              corporation = bundle.corporation
              entity.cash >= bundle.price_per_share && can_gain?(entity, bundle) &&
                !@round.players_sold[entity][corporation] &&
                (can_buy_multiple?(entity, corporation, bundle.owner) || !bought?)
            else
              super
            end
          end

          def get_par_prices(entity, corp)
            if corp.id == 'SC'
              @game
                .stock_market
                .par_prices
                .select { |p| p.price <= entity.cash }
            else
              super
            end
          end

          def process_par(action)
            if action.corporation.id == 'SC'
              share_price = action.share_price
              corporation = action.corporation
              parrer = action.entity
              raise GameError, "#{corporation} cannot be parred" unless @game.can_par?(corporation, parrer)

              @game.par_corporation(corporation, share_price)
              share = corporation.shares.first
              bundle = share.to_bundle
              @game.share_pool.buy_shares(action.entity,
                                          bundle,
                                          exchange: corporation.par_via_exchange,
                                          exchange_price: bundle.price_per_share)

              @game.add_extra_train_when_sc_pars(corporation)

              # SC chooses home token now.
              @game.place_home_token(corporation)
              corporation.par_via_exchange.close!

              track_action(action, corporation)
            else
              super
            end
          end
        end
      end
    end
  end
end
