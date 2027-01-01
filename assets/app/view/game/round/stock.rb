# frozen_string_literal: true

require 'view/game/actionable'
require 'view/game/bank'
require 'view/game/cash_crisis'
require 'view/game/buy_sell_shares'
require 'view/game/company'
require 'view/game/corporation'
require 'view/game/par'
require 'view/game/par_chart'
require 'view/game/players'
require 'view/game/sell_shares'
require 'view/game/stock_market'
require 'view/game/tranches'
require 'view/game/bid'
require 'view/game/buy_value_input'
require 'view/game/ipo_rows'
require 'view/game/merge_side_payment'

module View
  module Game
    module Round
      class Stock < Snabberb::Component
        include Lib::Settings
        include Actionable

        needs :selected_corporation, default: nil, store: true
        needs :selected_company, default: nil, store: true
        needs :last_player, default: nil, store: true
        needs :corporation_to_par, default: nil, store: true
        needs :show_other_players, default: nil, store: true
        needs :flexible_player, default: nil, store: true
        needs :show_sr_hand, default: false, store: true
        needs :merge_terms, default: nil, store: true

        def render
          round = @game.round
          @step = round.active_step
          entity = @step.current_entity
          @current_actions = round.actions_for(entity)

          @selected_corporation ||= @step.selected_corporation if @step.respond_to?(:selected_corporation)
          @auctioning_corporation = @step.auctioning_corporation if @step.respond_to?(:auctioning_corporation)
          @selected_corporation ||= @auctioning_corporation
          @auctioning_company = @step.auctioning_company if @step.respond_to?(:auctioning_company)
          @selected_company ||= @auctioning_company
          @mergeable_entity = @step.mergeable_entity if @step.respond_to?(:mergeable_entity)
          @price_protection = @step.price_protection if @step.respond_to?(:price_protection)
          @selected_corporation ||= @price_protection&.corporation

          @bank_first = @step.respond_to?(:bank_first?) && @step.bank_first?

          @hide_corporations = @step.respond_to?(:hide_corporations?) && @step.hide_corporations?

          @current_entity = @step.current_entity
          if @last_player != @current_entity && !@auctioning_corporation
            store(:selected_corporation, nil, skip: true)
            store(:last_player, @current_entity, skip: true)
            store(:corporation_to_par, nil, skip: true)
            store(:show_sr_hand, false, skip: true)
            store(:merge_terms, nil, skip: true)
          end

          if @current_actions.include?('par') && @step.respond_to?(:companies_pending_par) && !@step.companies_pending_par.empty?
            return h(:div, render_company_pending_par)
          end
          return render_select_par_slot if @corporation_to_par && @current_actions.include?('par')

          children = []

          if @step.respond_to?(:cash_crisis?) && @step.cash_crisis?
            children << h(CashCrisis)
          elsif @current_actions.include?('bankrupt')
            children.concat(render_bankruptcy)
          end
          children << h(Choose) if @current_actions.include?('choose') && @step.choice_available?(@current_entity)
          children << h(FlexibleBuy) if @current_actions.include?('buy_shares') && @flexible_player

          if @step.respond_to?(:must_sell?) && @step.must_sell?(@current_entity)
            children << if @game.num_certs(@current_entity) > @game.cert_limit(@current_entity)
                          h('div.margined', 'Must sell stock: above certificate limit')
                        elsif @step.respond_to?(:must_sell_corporations)
                          corps_over_limit = @step.must_sell_corporations(@current_entity).map(&:name).join(', ')
                          h('div.margined', "Must sell stock: above 60% limit in #{corps_over_limit}")
                        else
                          h('div.margined', 'Must sell stock: above 60% limit in corporation(s)')
                        end
          end

          if @price_protection
            num_presentation = @game.share_pool.num_presentation(@price_protection)
            children << h('div.margined',
                          "You can price protect #{num_presentation} of #{@price_protection.corporation.name} "\
                          "for #{@game.format_currency(@price_protection.price)}")
          end

          children.concat(render_buttons)
          children << render_merge_panel if @current_actions.include?('merge')
          children << render_bid if should_render_bid?
          children << h(SpecialBuy) if @current_actions.include?('special_buy')
          children.concat(render_failed_merge) if @current_actions.include?('failed_merge')
          children.concat(render_bank_companies) if @bank_first
          children.concat(render_corporations) unless @hide_corporations
          children.concat(render_mergeable_entities) if @current_actions.include?('merge')
          if @current_actions.include?('sell_company') ||
             (@current_actions.include?('choose') && @step.respond_to?(:choice_companies))
            children.concat(render_player_companies)
          end
          children.concat(render_ipo_rows) if @game.show_ipo_rows?
          children.concat(render_bank_companies) unless @bank_first
          children << render_show_hand_button unless @game.hand_companies_for_stock_round.empty?
          children.concat(render_hand_companies) if show_sr_hand?
          children << h(Players, game: @game)
          if @current_actions.include?('buy_company') && @step.respond_to?(:purchasable_companies)
            companies = @step.purchasable_companies(@current_entity)
            children << h(BuyCompanyFromOtherPlayer, game: @game, companies: companies) unless companies.empty?
          end
          children << render_bank
          children << h(StockMarket, game: @game, show_bank: true, show_tranches: false)

          h(:div, children)
        end

        def render_company_pending_par
          children = []

          company = @step.companies_pending_par.first
          @game.abilities(company, :shares).shares&.each do |share|
            next unless share.president

            children << h(Corporation, corporation: share.corporation)
            children << if @game.respond_to?(:par_chart) && @game.par_chart
                          h(ParChart, corporation_to_par: share.corporation)
                        else
                          h(Par, corporation: share.corporation)
                        end
          end

          children
        end

        def render_buttons
          buttons = []
          buttons.concat(render_merge_button) if @current_actions.include?('merge')
          buttons.concat(render_payoff_player_debt_button) if @current_actions.include?('payoff_player_debt')
          buttons.concat(render_payoff_player_debt_partial_button) if @current_actions.include?('payoff_player_debt_partial')
          buttons.concat(render_take_loan) if @current_actions.include?('take_loan')
          buttons.concat(render_payoff_loan) if @current_actions.include?('payoff_loan')
          buttons.any? ? [h(:div, buttons)] : []
        end

        def render_merge_button
          selected_corporation = @selected_corporation
          actor = @step.respond_to?(:merge_actor) ? @step.merge_actor : @mergeable_entity

          merge = lambda do
            if selected_corporation
              terms = selected_merge_terms(selected_corporation)
              deal = if @step.respond_to?(:merge_deal_text)
                       @step.merge_deal_text(@mergeable_entity, selected_corporation, **terms)
                     end
              consent = deal ? { deal: deal } : {}

              do_merge = lambda do
                to_merge = if selected_corporation.corporation?
                             { corporation: selected_corporation }
                           else
                             { minor: selected_corporation }
                           end
                process_action(Engine::Action::Merge.new(actor, **to_merge, **terms))
              end

              if @mergeable_entity.owner == selected_corporation.owner
                do_merge.call
              else
                check_consent(actor, merge_consenter(actor, selected_corporation), do_merge, **consent)
              end
            else
              store(:flash_opts, 'Select a corporation to merge with')
            end
          end

          [h(:button, { on: { click: merge } }, @step.merge_action)]
        end

        def merge_consenter(actor, selected_corporation)
          return selected_corporation.owner unless actor.player?

          [@mergeable_entity.owner, selected_corporation.owner].find { |player| player != actor }
        end

        def selected_merge_terms(selected_corporation)
          target, terms = store[:merge_terms]
          target == selected_corporation ? terms : {}
        end

        def render_merge_panel
          selected = @selected_corporation
          selected = nil if selected && !@step.mergeable_entities.include?(selected)
          rows = [h(:div, { style: { fontWeight: 'bold' } }, merge_target_text(selected))]
          rows << render_side_payment(selected) if @step.respond_to?(:merge_side_payment?) && @step.merge_side_payment?
          props = {
            style: {
              display: 'inline-flex',
              flexDirection: 'column',
              gap: '0.4rem',
              minWidth: '28rem',
              padding: '0.5rem 0.75rem',
              margin: '0.3rem 0',
              border: '1px solid currentColor',
              borderRadius: '0.3rem',
            },
          }
          h(:div, [h(:div, props, rows)])
        end

        def render_side_payment(selected)
          h(MergeSidePayment, game: @game, step: @step, corporation: @mergeable_entity, target: selected)
        end

        def merge_target_text(selected)
          return "Select what to merge into #{@mergeable_entity.name}" unless selected

          owner = selected.owner
          name = owner && owner != @mergeable_entity.owner ? "#{selected.name} (#{owner.name})" : selected.name
          "Merge #{name} into #{@mergeable_entity.name}"
        end

        def render_bankruptcy
          resign = lambda do
            process_action(Engine::Action::Bankrupt.new(@current_entity))
          end

          props = {
            style: {
              width: 'max-content',
            },
            on: { click: resign },
          }

          [h(:div, [
            h(:button, props, 'Declare Bankruptcy'),
            h(:div, @step.bankruptcy_description(@current_entity)),
          ])]
        end

        def render_payoff_player_debt_button
          payoffdebt = lambda do
            process_action(Engine::Action::PayoffPlayerDebt.new(@current_entity))
          end
          partial = @current_entity.cash < @current_entity.debt
          amount = [@current_entity.cash, @current_entity.debt].min
          [h(:button, { on: { click: payoffdebt } },
             "Pay off debt#{' (Partial)' if partial} - #{@game.format_currency(amount)}")]
        end

        def render_payoff_player_debt_partial_button
          max_payoff = [@current_entity.cash, @current_entity.debt].min

          input = h(
            'input.no_margin',
            style: {
              height: '1.2rem',
              width: '4rem',
              padding: '0 0 0 0.2rem',
            },
            attrs: {
              type: 'number',
              min: 1,
              max: max_payoff,
              value: max_payoff,
            },
          )

          payoff_debt_partial = lambda do
            amount = input.JS['elm'].JS['value'].to_i
            process_action(Engine::Action::PayoffPlayerDebtPartial.new(@current_entity, amount: amount))
            Native(input)&.elm&.value = @current_entity.cash if amount > @current_entity.cash
          end

          [h(:div, [
               input,
               h(:button, { on: { click: payoff_debt_partial } },
                 'Partially pay off debt'),
          ])]
        end

        def render_failed_merge
          return [] unless @step.merge_failed?

          failed_merge = lambda do
            process_action(Engine::Action::Undo.new(@game.current_entity, action_id: @step.action_id_before_merge))
            process_action(Engine::Action::FailedMerge.new(@game.current_entity,
                                                           corporations: @step.merging_corporations))
          end

          text = 'The merger has failed. The President did not have a share to donate to the system. ' \
                 "Press the 'Merge Failed' button to continue. You will not be able to undo to this point afterwards."
          [h(:div, text),
           h(:button, { on: { click: failed_merge } }, 'Merge Failed')]
        end

        def render_corporations
          props = {
            style: {
              display: 'inline-block',
              verticalAlign: 'top',
            },
          }

          merging = @step.respond_to?(:merge_in_progress?) && @step.merge_in_progress?

          corporations = if @step.respond_to?(:visible_corporations)
                           @step.visible_corporations
                         else
                           @game.sorted_corporations.reject(&:closed?)
                         end

          corporations.map do |corporation|
            next if @auctioning_corporation && @auctioning_corporation != corporation
            next if @mergeable_entity && @mergeable_entity != corporation
            next if @price_protection && @price_protection.corporation != corporation

            children = []
            children.concat(render_subsidiaries)
            input = render_input(corporation) if @game.corporation_available?(corporation)
            children << h(Corporation, corporation: corporation, interactive: input || merging)
            children << input if input && @selected_corporation == corporation
            h(:div, props, children)
          end.compact
        end

        def render_input(corporation)
          inputs =
            if @step.respond_to?(:ipo_type)
              [
                corporation.ipoed ? h(BuySellShares, corporation: corporation) : render_pre_ipo(corporation),
                render_loan(corporation),
              ]
            else
              [render_loan(corporation)]
            end
          inputs << h(IssueShares, entity: corporation) if @step.actions(corporation).intersect?(%w[buy_shares sell_shares])
          inputs << h(BuyTrains, corporation: corporation) if @step.actions(corporation).include?('buy_train')
          inputs << h(ScrapTrains, corporation: corporation) if @step.actions(corporation).include?('scrap_train')
          inputs << h(Choose, entity: corporation) if @current_actions.include?('choose') && @step.choice_available?(corporation)
          inputs << render_buy_corporation_input(corporation)
          inputs = inputs.compact
          h('div.margined_bottom', { style: { width: '20rem' } }, inputs) if inputs.any?
        end

        def render_buy_corporation_input(corporation)
          return unless @current_actions.include?('buy_corporation')
          return if !@step.respond_to?(:can_buy_corporation?) || !@step.can_buy_corporation?(@current_entity, corporation)

          min_price, max_price = @step.price_range(@current_entity, corporation)
          h(BuyValueInput, value: min_price, min_value: min_price,
                           max_value: max_price, size: max_price.to_s.size, selected_entity: corporation)
        end

        def render_pre_ipo(corporation)
          children = []

          type = @step.ipo_type(corporation)
          case type
          when :par
            children << h(Par, corporation: corporation) if @current_actions.include?('par')
          when :bid
            children << h(Bid, entity: @current_entity, biddable: corporation) if should_render_bid?
          when :form
            children << h(FormCorporation, corporation: corporation) if @current_actions.include?('par')
          when String
            children << h(:div, type)
          end
          children << h(BuySellShares, corporation: corporation)

          children.compact!
          return h(:div, children) unless children.empty?

          nil
        end

        def render_subsidiaries
          return [] unless @current_actions.include?('assign')

          @step.available_subsidiaries.map do |company|
            h(Company, company: company)
          end
        end

        def render_loan(corporation)
          return unless @step.actions(corporation).include?('take_loan')

          take_loan = lambda do
            process_action(Engine::Action::TakeLoan.new(
              corporation,
              loan: @game.loans[0],
            ))
          end

          h(:button, { on: { click: take_loan } }, 'Take Loan')
        end

        def render_mergeable_entities
          return unless @step.current_actions.include?('merge')
          return unless @step.mergeable_entities

          children = []

          props = {
            style: {
              margin: '0.5rem 1rem 0 0',
            },
          }
          children << h(:div, props, @step.mergeable_type(@mergeable_entity))

          hidden_corps = false
          @show_other_players = true if @step.show_other_players?
          @step.mergeable_entities.each do |target|
            if @show_other_players || target.owner == @mergeable_entity.owner || !target.owner
              children << h(Corporation, corporation: target, selected_corporation: @selected_corporation)
            else
              hidden_corps = true
            end
          end

          button_props = {
            style: {
              display: 'grid',
              gridColumn: '1/4',
              width: 'max-content',
            },
          }

          if hidden_corps
            children << h('button',
                          { on: { click: -> { store(:show_other_players, true) } }, **button_props },
                          'Show corporations from other players')
          elsif @show_other_players
            children << h('button',
                          { on: { click: -> { store(:show_other_players, false) } }, **button_props },
                          'Hide corporations from other players')
          end

          children
        end

        def render_player_companies
          props = {
            style: {
              display: 'inline-block',
              verticalAlign: 'top',
            },
          }

          sellable = @current_actions.include?('sell_company') ? @step.sellable_companies(@current_entity) : []
          choosable = []
          if @current_actions.include?('choose') && @step.respond_to?(:choice_companies)
            choosable = @step.choice_companies(@current_entity)
          end

          (sellable | choosable).map do |company|
            children = []
            children << h(Company, company: company)
            if @selected_company == company && sellable.include?(company)
              children << h('div.margined_bottom', { style: { width: '20rem' } }, render_sell_input(company))
            end
            children << h(Choose, entity: company) if choosable.include?(company)
            h(:div, props, children)
          end
        end

        def render_sell_input(company)
          price = @step.sell_price(company)
          buy = lambda do
            process_action(Engine::Action::SellCompany.new(
              @current_entity,
              company: company,
              price: price
            ))
            store(:selected_company, nil, skip: true)
          end
          [h(:button,
             { on: { click: buy } },
             "Sell #{@selected_company.sym} to Bank for #{@game.format_currency(price)}")]
        end

        def render_bank_companies
          props = {
            style: {
              display: 'inline-block',
              verticalAlign: 'top',
            },
          }

          @game.buyable_bank_owned_companies.map do |company|
            inputs = []
            inputs.concat(render_buy_input(company)) if @current_actions.include?('buy_company')
            inputs.concat(render_company_bid_input(company)) if should_render_bid?

            children = []
            children << h(Company, company: company,
                                   bids: (should_render_bid? ? @step.bids[company] : nil),
                                   interactive: !inputs.empty?)
            if !inputs.empty? && @selected_company == company
              children << h('div.margined_bottom', { style: { width: '20rem' } }, inputs)
            end
            h(:div, props, children)
          end
        end

        def render_buy_input(company)
          return [] unless @step.can_buy_company?(@current_entity, company)
          return render_buy_input_interval(company) if company.interval

          buy = lambda do
            process_action(Engine::Action::BuyCompany.new(
              @current_entity,
              company: company,
              price: company.value,
            ))
            store(:selected_company, nil, skip: true)
          end
          [h(:button,
             { on: { click: buy } },
             "Buy #{company.sym} from Bank for #{@game.format_currency(company.value)}")]
        end

        def render_buy_input_interval(company)
          prices = company.interval.sort

          buy_buttons = prices.map do |price|
            buy = lambda do
              process_action(Engine::Action::BuyCompany.new(
                @current_entity,
                company: company,
                price: price,
              ))
            end

            props = {
              style: {
                width: 'calc(17.5rem/6)',
                padding: '0.2rem',
              },
              on: { click: buy },
            }

            h('button.small.buy_company', props, @game.format_currency(price).to_s)
          end

          div_class = buy_buttons.size < 5 ? '.inline' : ''
          [h(:div, [
            h("div#{div_class}", { style: { marginTop: '0.5rem' } }, "Buy #{company.sym}: "),
            *buy_buttons,
          ])]
        end

        def render_company_bid_input(company)
          return [] if !@step.respond_to?(:can_bid_company?) || !@step.can_bid_company?(@current_entity, company)

          [h(Bid, entity: @current_entity, biddable: company)]
        end

        def render_hand_companies
          props = {
            style: {
              display: 'inline-block',
              verticalAlign: 'top',
            },
          }

          @game.hand_companies_for_stock_round.map do |company|
            inputs = []
            inputs.concat(render_buy_input(company)) if @current_actions.include?('buy_company')

            children = []
            children << h(Company, company: company, interactive: !inputs.empty?)
            if !inputs.empty? && @selected_company == company
              children << h('div.margined_bottom', { style: { width: '20rem' } }, inputs)
            end
            h(:div, props, children)
          end
        end

        def render_show_hand_button
          return nil unless @current_entity.player?

          user_name = @user&.dig('name')
          user_in_game = !hotseat? && user_name && @game.players.map(&:name).include?(user_name)
          user_is_this_player = !hotseat? && @user&.dig('name') == @current_entity.name
          user_in_master_mode = user_in_game && Lib::Storage[@game.id]&.dig('master_mode')
          can_show_hand = user_is_this_player || user_in_master_mode || hotseat?

          toggle = lambda do
            if can_show_hand
              store(:show_sr_hand, !@show_sr_hand)
            else
              store(:flash_opts, 'Enter master mode to reveal hand. Use this feature fairly.')
            end
          end

          props = {
            style: {
              display: 'block',
              width: '8.5rem',
              padding: '0.2rem',
              margin: '0.4rem',
            },
            on: { click: toggle },
          }

          h(:button, props, "#{show_sr_hand? ? 'Hide' : 'Show'} Player Hand")
        end

        def show_sr_hand?
          @show_sr_hand
        end

        def render_ipo_rows
          div_props = {
            style: {
              display: 'inline-block',
            },
          }
          ipo_cards = h(IpoRows, game: @game, show_first: true)
          [h(:div, div_props, ipo_cards)]
        end

        def render_bank
          children = []
          props = {
            style: {
              marginBottom: '1rem',
            },
          }
          children << h(Tranches, game: @game) if @game.respond_to?(:tranches)
          children << h(TrainSchedule, game: @game) unless @game.depot.trains.empty?
          h(:div, props, children)
        end

        def render_select_par_slot
          children = [h(:div, [h(:button, { on: { click: -> { store(:corporation_to_par, nil) } } }, 'Cancel (Par)')])]
          children << h(Corporation, corporation: @corporation_to_par)
          children << h(ParChart, corporation_to_par: @corporation_to_par)

          h(:div, children)
        end

        def render_take_loan
          take_loan = lambda do
            process_action(Engine::Action::TakeLoan.new(@current_entity, loan: nil))
          end
          [h(:button, { on: { click: take_loan } }, "Take Loan (#{@game.format_currency(@game.loan_amount)})")]
        end

        def render_payoff_loan
          payoff_loan = lambda do
            process_action(Engine::Action::PayoffLoan.new(@current_entity, loan: nil))
          end
          [h(:button, { on: { click: payoff_loan } }, "Payoff Loan (#{@game.format_currency(@game.loan_amount)})")]
        end

        def render_bid
          children = []
          if @step.respond_to?(:can_bid?) && @step.can_bid?(@current_entity)
            children << h(Bid, entity: @current_entity, biddable: @step.bid_entity)
          end
          h(:div, children)
        end

        def should_render_bid?
          @current_actions.include?('bid') || @step.auctioneer?
        end
      end
    end
  end
end
