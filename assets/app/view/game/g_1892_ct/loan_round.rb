# frozen_string_literal: true

require 'view/game/bank'
require 'view/game/choose'
require 'view/game/company'
require 'view/game/corporation'
require 'view/game/players'

module View
  module Game
    module G1892CT
      class LoanRound < Snabberb::Component
        needs :game

        def render
          round = @game.round
          step = round.active_step
          actions = round.actions_for(step.current_entity)

          children = []
          children << h(Choose) if actions.include?('choose')
          children.concat(render_corporations)
          children.concat(render_companies)
          children << h(Players, game: @game)
          children << render_banks

          h(:div, { style: { marginTop: '1rem' } }, children)
        end

        def render_corporations
          corporations = @game.stock_round_corporations.reject { |corporation| corporation == @game.bom }
          corporations.map { |corporation| render_card(h(Corporation, corporation: corporation)) }
        end

        def render_banks
          h(:div, [render_card(h(Corporation, corporation: @game.bom)), render_card(h(Bank, game: @game))])
        end

        def render_companies
          @game.buyable_bank_owned_companies.map { |company| render_card(h(Company, company: company)) }
        end

        def render_card(card)
          h(:div, { style: { display: 'inline-block', verticalAlign: 'top' } }, [card])
        end
      end
    end
  end
end
