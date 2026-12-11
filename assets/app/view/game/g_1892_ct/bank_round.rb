# frozen_string_literal: true

require 'view/game/actionable'
require 'view/game/emergency_money'
require 'view/game/g_1892_ct/loan_round'

module View
  module Game
    module G1892CT
      class BankRound < LoanRound
        include Actionable
        include EmergencyMoney

        EMERGENCY_ACTIONS = %w[sell_shares bankrupt].freeze

        def render
          step = @game.round.active_step
          player = step&.current_entity
          actions = (player && @game.round.actions_for(player)) || []

          children = []
          children << h('div.margined', { style: { fontWeight: 'bold' } }, @game.wwi_status) if @game.wwi?
          children << h('div.margined', status(step, player, actions)) if player
          children << h(Choose) if actions.include?('choose')
          children.concat(render_emergency_money_raising(player)) if actions.intersect?(EMERGENCY_ACTIONS)
          children << h(Players, game: @game)
          children << render_banks

          h(:div, { style: { marginTop: '1rem' } }, children)
        end

        def status(step, player, actions)
          loans = "#{player.name} holds #{player.loans.size} loan#{player.loans.size == 1 ? '' : 's'} "\
                  "and has #{@game.format_currency(player.cash)}"
          return loans unless step.respond_to?(:interest_owed)

          owes = "#{player.name} owes #{@game.format_currency(step.interest_owed)} interest and has "\
                 "#{@game.format_currency(player.cash)}"
          return "#{owes}, but cannot sell shares or take loans to pay it." if actions.include?('bankrupt')

          "#{owes}, and must sell shares or take loans to pay it."
        end
      end
    end
  end
end
