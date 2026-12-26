# frozen_string_literal: true

require_relative 'base'

module Engine
  module Step
    class CompanyPendingPar < Base
      ACTIONS = %w[par].freeze

      def description
        'Choose Corporation Par Value'
      end

      def actions(entity)
        return [] unless current_entity == entity

        ACTIONS
      end

      def active?
        companies_pending_par.any?
      end

      def active_entities
        [@round.companies_pending_par.first&.owner].compact
      end

      def process_par(action)
        share_price = action.share_price
        corporation = action.corporation
        @game.par_corporation(corporation, share_price)
        corporation.ipoed = true
        @log << "#{action.entity.name} #{@game.ipo_verb(corporation)} #{corporation.name} at "\
                "#{@game.format_currency(share_price.price)}"
        if corporation.par_pending
          corporation.par_pending = false
          @game.float_corporation(corporation) if corporation.floatable && corporation.floated?
        end
        @game.after_par(corporation)
        @round.companies_pending_par.shift
      end

      def companies_pending_par
        @round.companies_pending_par
      end

      def get_par_prices(_entity, _corp)
        @game
          .stock_market
          .par_prices
      end

      def round_state
        {
          companies_pending_par: [],
        }
      end
    end
  end
end
