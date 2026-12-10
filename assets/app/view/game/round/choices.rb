# frozen_string_literal: true

require 'view/game/bank'
require 'view/game/company'
require 'view/game/corporation'
require 'view/game/players'

module View
  module Game
    module Round
      class Choices < Snabberb::Component
        needs :game

        def render
          round = @game.round
          @step = round.active_step
          entity = @step.current_entity
          @current_actions = round.actions_for(entity)

          children = []
          children << h(Choose) if @current_actions.include?('choose')

          div_props = {
            style: {
              display: 'flex',
              maxWidth: '100%',
              width: 'max-content',
            },
          }

          choices = h(:div, div_props, children)
          context = render_context
          return choices if context.empty?

          h(:div, { style: { marginTop: '1rem' } }, [choices, *context])
        end

        def render_context
          context = []
          context.concat(render_corporations) if @step.respond_to?(:visible_corporations)
          context.concat(render_companies) if @step.respond_to?(:visible_companies)
          if @step.respond_to?(:show_players_and_bank?) && @step.show_players_and_bank?
            context << h(Players, game: @game)
            context << h(Bank, game: @game)
          end
          context
        end

        def render_corporations
          @step.visible_corporations.map { |corporation| render_card(h(Corporation, corporation: corporation)) }
        end

        def render_companies
          @step.visible_companies.map { |company| render_card(h(Company, company: company)) }
        end

        def render_card(card)
          h(:div, { style: { display: 'inline-block', verticalAlign: 'top' } }, [card])
        end
      end
    end
  end
end
