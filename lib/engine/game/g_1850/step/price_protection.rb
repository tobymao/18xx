# frozen_string_literal: true

require_relative '../../g_1870/step/price_protection'

module Engine
  module Game
    module G1850
      module Step
        class PriceProtection < G1870::Step::PriceProtection
          def price_protection_seller
            @game.sell_queue.dig(0, 2)
          end

          def can_buy?(entity, bundle)
            return false unless bundle&.buyable
            return false unless bundle == price_protection

            have_cert_room = if bundle.corporation.counts_for_limit
                               @game.num_certs(entity, price_protecting: true) + bundle.num_shares <= @game.cert_limit
                             else
                               true # can price protect yellow/green/brown even if over cert limit
                             end

            entity.cash >= bundle.price &&
              price_protection_seller != entity &&
              have_cert_room
          end

          def process_pass(_action, forced = false)
            bundle, = @game.sell_queue.shift

            verb = forced ? 'can\'t' : 'doesn\'t'
            num_presentation = @game.share_pool.num_presentation(bundle)
            @log << "#{bundle.corporation.owner.name} #{verb} price protect #{num_presentation} of #{bundle.corporation.name}"

            @game.drop_share_price_for_sale(bundle)

            @round.recalculate_order if @round.respond_to?(:recalculate_order)
          end
        end
      end
    end
  end
end
