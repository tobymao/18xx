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
        end
      end
    end
  end
end
