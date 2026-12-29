# frozen_string_literal: true

require 'lib/truncate'
require 'view/game/actionable'
require 'view/game/corporation'

module View
  module Game
    class Abilities < Snabberb::Component
      include Actionable

      needs :show_other_abilities, default: false, store: true
      needs :combo_checkboxes, default: {}, store: false
      needs :combos_only, default: false
      needs :selected_corporation, default: nil, store: true

      def render
        return render_ability_combos(@game.round.current_entity) if @combos_only

        companies = @game.companies.select do |company|
          company.owner &&
            !company.closed? &&
            actions_for(company).any? &&
            @game.entity_can_use_company?(@game.current_entity, company)
        end
        return h(:div) if companies.empty? || @game.round.current_entity&.company?

        current, others = companies.partition { |company| @game.current_entity.player == company.player }

        children = [
          h('h3.inline', { style: { marginRight: '0.5rem' } }, 'Abilities:'),
          *render_companies(current),
        ]

        if others.any?
          others.sort! { |company| company.player&.name == @user&.dig(:name) ? 0 : 1 }

          toggle_show = lambda do
            store(:selected_company, nil, skip: true)
            store(:show_other_abilities, !@show_other_abilities)
          end

          props = {
            attrs: { title: "#{@show_other_abilities ? 'Hide' : 'Show'} companies of other players" },
            style: { width: '7.3rem', margin: '0 0 0 0.5rem' },
            on: { click: toggle_show },
          }
          children << h(:button, props, "#{@show_other_abilities ? 'Hide' : 'Show'} Others")
          children << h(:div, render_companies(others)) if @show_other_abilities
        end

        if companies.include?(@selected_company)
          children << h(:div, { style: { margin: '0.5rem 0 0 0', maxWidth: '60rem' } }, @selected_company.desc)
          children.concat(render_actions)
        end

        h(:div, { style: { marginBottom: '0.5rem' } }, children)
      end

      def render_companies(companies)
        companies.map do |company|
          props = {
            on: {
              click: lambda do
                @combo_checkboxes.each { |_, checkbox| Native(checkbox)&.elm&.checked = false }
                store(:selected_combos, [], skip: true)

                store(:tile_selector, nil, skip: true)
                store(:selected_company, @selected_company == company ? nil : company)
              end,
            },
          }
          props[:class] = { active: true } if @selected_company == company

          company_name = company.name.truncate(company.owner.name.size < 5 ? 32 : 19)
          company_name = "[#{@game.company_size_str(company)}] #{company_name}" if @game.respond_to?(:company_size_str)

          owner_name = company.owner.name.truncate

          h(:button, props, "#{company_name} (#{owner_name})")
        end.compact
      end

      def render_actions
        actions = actions_for(@selected_company)

        views = []
        views << render_purchase_train_button if actions.include?('purchase_train')
        views << render_sell_company_button if actions.include?('sell_company')
        views << render_close_company_button if actions.include?('manual_close_company')
        views << render_ability_choice_buttons if actions.include?('choose_ability')
        views << render_assign_corporation_buttons if actions.include?('assign') &&
          @game.abilities(@selected_company, :assign_corporation)
        views << render_ability_combos(@selected_company) if actions.include?('lay_tile')
        views << h(Exchange) if actions.include?('buy_shares')
        views << h(Map, game: @game) if !@game.round.is_a?(Engine::Round::Operating) &&
          actions.intersect?(%w[lay_tile place_token])
        if actions.include?('buy_train') && !@game.round.active_step.respond_to?(:buyable_trains)
          views << h(BuyTrains, show_other_players: false, corporation: @selected_company.owner)
        end

        views
      end

      def render_assign_corporation_buttons
        step = @game.round.step_for(@selected_company, 'assign')
        corporations = step.assignable_corporations(@selected_company)
        return h(:div) if corporations.empty?

        buttons = corporations.map do |corp|
          click = lambda do
            process_action(Engine::Action::Assign.new(@selected_company, target: corp))
          end
          h(:button, { on: { click: click } }, "Assign to #{corp.name}")
        end
        h(:div, buttons)
      end

      private

      def actions_for(company)
        @game.round.actions_for(company)
      end

      # Render a button for the purchase train action that purchases the
      # currently available depot train
      def render_purchase_train_button
        purchase = lambda do
          process_action(Engine::Action::PurchaseTrain.new(
            @selected_company
          ))
        end
        ability = @game.abilities(@selected_company, :purchase_train)
        # Show the train that will be bought on the button
        train = @game.depot.depot_trains.first
        button_text = if ability&.free
                        "Acquire #{train.name} train from depot"
                      else
                        "Purchase #{train.name} for #{@game.format_currency(train.price)}"
                      end
        h(:button, { on: { click: purchase } }, button_text)
      end

      def render_sell_company_button
        sell = lambda do
          process_action(Engine::Action::SellCompany.new(
            @game.current_entity,
            company: @selected_company,
            price: @selected_company.value
          ))
        end

        h(:button, { on: { click: sell } }, "Sell company (#{@game.format_currency(@selected_company.value)})")
      end

      def render_close_company_button
        close = lambda do
          process_action(Engine::Action::ManualCloseCompany.new(
            @selected_company,
          ))
        end

        h(:button, { on: { click: close } }, 'Close company')
      end

      def render_ability_choice_buttons
        step = @game.round.step_for(@selected_company, 'choose_ability')
        return render_entity_ability_choices(step) if step.respond_to?(:entity_choices_ability)

        render_ability_choices(step.choices_ability(@selected_company))
      end

      def render_entity_ability_choices(step)
        cards = step.entity_choices_ability(@selected_company).map do |entity, choices|
          children = [h(Corporation, corporation: entity)]
          children << render_ability_choices(choices, column: true) if entity == @selected_corporation
          h(:div, children)
        end

        h(:div, { style: { display: 'flex', flexWrap: 'wrap', gap: '0.5rem', marginTop: '0.5rem' } }, cards)
      end

      def render_ability_choices(choices, column: false)
        ability_choice_buttons = choices.map do |choice, label|
          label ||= choice
          click = lambda do
            store(:selected_corporation, nil, skip: true)
            process_action(Engine::Action::ChooseAbility.new(
              @selected_company,
              choice: choice,
            ))
          end

          props = {
            style: {
              padding: '0.2rem 0.2rem',
            },
            on: { click: click },
          }
          props[:style][:width] = '100%' if column
          h('button', props, label)
        end
        return h(:div, [*ability_choice_buttons]) unless column

        h(:div, { style: { display: 'flex', flexDirection: 'column', marginTop: '4px' } }, ability_choice_buttons)
      end

      def render_ability_combos(entity)
        return '' unless entity&.company?
        return '' unless @game.abilities(entity, :tile_lay)

        @selected_combos ||= []

        rendered_combos = @game.ability_combo_entities(entity).map do |company|
          id = company.sym
          elm_id = "#{company.id}-combine-with-#{company.sym}"

          checked = @selected_combos.include?(id)

          label_props = {
            attrs: { for: elm_id },
            style: { cursor: 'pointer' },
          }
          input_props = {
            attrs: {
              id: elm_id,
              type: 'checkbox',
              checked: checked,
              disabled: checked ? false : !@game.valid_combos?([company, entity, *@selected_combos]),
            },
            on: {
              click: lambda {
                if @selected_combos.include?(id)
                  @selected_combos.delete(id)
                else
                  @selected_combos << id
                end

                store(:selected_combos, @selected_combos, skip: false)
              },
            },
          }

          h(
            :div,
            {},
            [
              (@combo_checkboxes[elm_id] = h('input', input_props)),
              h(:label, label_props, company.name.to_s),
            ],
          )
        end

        return '' if rendered_combos.empty?

        h(:div, {}, [
            h(:br),
            h('h4.inline', {}, 'Combine with:'),
            *rendered_combos,
          ])
      end
    end
  end
end
