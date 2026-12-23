# frozen_string_literal: true

require_relative '../../g_1870/step/price_protection'

module Engine
  module Game
    module G1832
      module Step
        class PriceProtection < G1870::Step::PriceProtection
          def process_buy_shares(action)
            corporation = price_protection.corporation
            _, _, _, original_price, original_place = @game.sell_queue.first

            super

            @game.restore_share_price(corporation, original_price, original_place)
          end

          def process_pass(_action, forced = false)
            bundle, = @game.sell_queue.shift

            verb = forced ? 'can\'t' : 'doesn\'t'
            num_presentation = @game.share_pool.num_presentation(bundle)
            @log << "#{bundle.corporation.owner.name} #{verb} price protect #{num_presentation} of #{bundle.corporation.name}"
          end
        end
      end
    end
  end
end
