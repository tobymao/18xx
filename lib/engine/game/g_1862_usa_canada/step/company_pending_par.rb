# frozen_string_literal: true

require_relative '../../../step/company_pending_par'

module Engine
  module Game
    module G1862UsaCanada
      module Step
        class CompanyPendingPar < Engine::Step::CompanyPendingPar
          def get_par_prices(entity, corporation)
            return super unless @game.nhsc_par_locked?(corporation)

            @game.nhsc_par_prices
          end

          def process_par(action)
            corporation = action.corporation
            @game.par_corporation(corporation, action.share_price)
            @game.share_pool.buy_shares(action.entity, corporation.presidents_share, exchange: :free)
            @game.after_par(corporation)
            @round.companies_pending_par.shift
          end
        end
      end
    end
  end
end
