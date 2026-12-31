# frozen_string_literal: true

require 'lib/settings'
require 'view/game/auto_action/base'

module View
  module Game
    module AutoAction
      class BuyShares < Base
        include Lib::Settings

        needs :buy_corporation, store: true, default: nil
        needs :buy_draft, store: true, default: nil

        SOURCE_HELP = "Click every source you're willing to buy from, in the order you prefer. "\
                      "If the game can't buy from your first choice, it tries the next one. "\
                      'Click a source again to remove it.'

        def name
          "Auto Buy Shares#{' (Enabled)' if @settings}"
        end

        def description
          'Deactivates when shares are sold or someone buys into your insecure corporations, '\
            'unless you choose to buy unconditionally.'
        end

        def render
          form = {}
          children = [h(:h3, name), h(:p, description)]

          if buyable.empty?
            children << h('p.italic', 'No corporations have purchasable shares')
            return children
          end

          children << h(:div, render_corporation_selector(form))
          children << h(Corporation, corporation: selected)
          children.concat(render_sources)
          children.concat(render_target)
          children << render_unconditional
          children << render_auto_pass
          children << render_preview
          children << render_actions

          children
        end

        def render_sources
          draft = current_draft
          buttons = source_options.map do |source|
            selected = draft[:sources].include?(source[:key])
            render_source_button(source, draft[:sources].index(source[:key]), selected)
          end

          [
            h(:h4, { style: { margin: '0.8rem 0 0.2rem 0' } }, 'Where to buy from'),
            (h(:p, { style: { margin: '0.2rem 0 0.4rem 0' } }, SOURCE_HELP) if buttons.size > 1),
            h(:div, { style: choice_row_style }, buttons),
          ].compact
        end

        def render_source_button(source, index, selected)
          badge = h(
            :span,
            {
              style: {
                display: 'inline-flex',
                alignItems: 'center',
                justifyContent: 'center',
                width: '1.1rem',
                height: '1.1rem',
                borderRadius: '50%',
                border: selected ? "1px solid #{color_for(:font)}" : '1px dashed currentColor',
                backgroundColor: selected ? color_for(:font) : 'transparent',
                color: selected ? color_for(:bg) : 'inherit',
                fontSize: '0.75rem',
                fontWeight: 'bold',
                marginRight: '0.35rem',
                boxSizing: 'border-box',
              },
            },
            selected ? (index + 1).to_s : ''
          )
          label = [badge, selected ? ' ' : '', h(:span, source[:name])]
          choice_button(label, id: "source_#{source[:id]}", selected: selected) do
            toggle_source(source[:key])
          end
        end

        def render_target
          draft = current_draft
          owned = owned_shares
          buttons = target_values(draft[:target]).map do |value|
            render_target_button(value, draft[:target] != 'float' && draft[:target].to_i == value)
          end
          buttons << render_float_button(draft[:target] == 'float') if show_until_float?

          [
            h(:h4, { style: { margin: '0.8rem 0 0.2rem 0' } }, 'Until you hold'),
            h(:p, { style: { margin: '0.2rem 0 0.4rem 0' } }, target_help(owned)),
            h(:div, { style: choice_row_style }, buttons),
          ]
        end

        def render_target_button(value, selected)
          choice_button(selected ? "✓ #{value}" : value.to_s,
                        id: "hold_#{value}",
                        selected: selected,
                        min_width: '2.2rem') do
            choose_target(value)
          end
        end

        def render_float_button(selected)
          choice_button(selected ? '✓ Until float' : 'Until float',
                        id: 'until_float',
                        selected: selected) do
            choose_target('float')
          end
        end

        def render_unconditional
          render_draft_checkbox('Even when players take actions that may impact you (Unconditionally Buy).',
                                'buy_unconditional',
                                :unconditional)
        end

        def render_auto_pass
          render_draft_checkbox('Switch to auto-pass after successful completion.', 'auto_pass_after', :auto_pass)
        end

        def render_draft_checkbox(label, id, key)
          checked = current_draft[key]
          checkbox = h(
            :input,
            {
              attrs: {
                type: 'checkbox',
                id: id,
                checked: checked,
              },
              props: { checked: checked },
              style: { margin: '0 0 0 0.2rem' },
              on: { change: ->(_event) { toggle_draft(key) } },
            }
          )
          h(:div, { style: { margin: '0.3rem 0 0.6rem 0' } }, [
            h(:label, { attrs: { for: id }, style: { cursor: 'pointer' } }, [
              checkbox,
              label,
            ]),
          ])
        end

        def render_preview
          text = preview_text(current_draft)
          h(
            :div,
            {
              attrs: { 'aria-live': 'polite' },
              style: {
                border: "1px solid #{color_for(:font)}",
                borderRadius: '6px',
                padding: '0.4rem 0.6rem',
                margin: '0.4rem 0 0.6rem 0',
                backgroundColor: convert_hex_to_rgba(color_for(:font), 0.08),
                color: color_for(:font),
              },
            },
            text
          )
        end

        def render_actions
          draft = current_draft
          disabled = draft[:sources].empty?
          label = @settings ? 'Update' : 'Enable'
          subchildren = [
            render_button(label, attrs: { id: @settings ? 'update_auto_buy' : 'enable_auto_buy', disabled: disabled }) do
              enable
            end,
          ]
          subchildren << render_disable if @settings
          h(:div, subchildren)
        end

        def render_corporation_selector(form)
          values = buyable.map do |entity|
            attrs = { value: entity.name }
            attrs[:selected] = true if selected == entity
            h(:option, { attrs: attrs }, entity.name)
          end
          buy_corp_change = lambda do
            corp = Native(form[:corporation]).elm&.value
            store(:buy_corporation, @game.corporation_by_id(corp))
          end

          [render_input('Corporation',
                        id: 'corporation',
                        el: 'select',
                        on: { input: buy_corp_change },
                        children: values, inputs: form)]
        end

        def choice_button(label, id:, selected:, min_width: nil, &block)
          style = { margin: '0' }
          style[:minWidth] = min_width if min_width
          if selected
            style[:fontWeight] = 'bold'
            style[:border] = '2px solid currentColor'
          end
          attrs = {
            type: :button,
            id: id,
            'aria-pressed': selected.to_s,
          }
          props = { attrs: attrs, style: style, on: { click: block } }
          props[:class] = { active: true } if selected
          h(:button, props, label)
        end

        def choice_row_style
          {
            display: 'flex',
            flexWrap: 'wrap',
            alignItems: 'center',
            gap: '0.4rem',
            margin: '0.2rem 0 0.6rem 0',
          }
        end

        def target_help(owned)
          held = owned == 1 ? '1 share' : "#{owned} shares"
          help = "Choose the total number of shares you'll hold, not how many more to buy. You hold #{held} now."
          help += ' Until float stops when the corporation floats.' if show_until_float?
          help
        end

        def preview_text(draft)
          return 'Choose at least one source.' if draft[:sources].empty?

          source_names = draft[:sources].map { |key| source_name(key) }
          source_phrase =
            if source_names.size == 1
              "from the #{source_names.first}"
            else
              rest = source_names.drop(1).map { |name| "the #{name}" }.join(', then ')
              "from the #{source_names.first} first, then #{rest}"
            end
          target_phrase =
            if draft[:target] == 'float'
              'until it floats'
            else
              count = draft[:target].to_i
              "until you hold #{count} #{count == 1 ? 'share' : 'shares'}"
            end
          separator = source_names.size == 1 ? ' ' : ', '
          sentence = "Buys #{selected.name} #{source_phrase}#{separator}#{target_phrase}"
          sentence += ', even when players take actions that may impact you' if draft[:unconditional]
          sentence += ', then auto-passes after it reaches the target' if draft[:auto_pass]
          "#{sentence}."
        end

        def toggle_source(key)
          sources = current_draft[:sources]
          updated = sources.include?(key) ? sources.reject { |source| source == key } : sources + [key]
          store_draft(current_draft.merge(sources: updated))
        end

        def choose_target(value)
          store_draft(current_draft.merge(target: value))
        end

        def toggle_draft(key)
          store_draft(current_draft.merge(key => !current_draft[key]))
        end

        def store_draft(updated)
          store(:buy_draft, updated.merge(signature: draft_signature), skip: false)
        end

        def current_draft
          signature = draft_signature
          stored = @buy_draft
          return offered_draft(stored) if stored.is_a?(Hash) && stored[:signature] == signature

          {
            signature: signature,
            sources: default_sources,
            target: default_target,
            auto_pass: default_auto_pass?,
            unconditional: default_unconditional?,
          }
        end

        def offered_draft(draft)
          sources = draft[:sources] & source_options.map { |source| source[:key] }
          sources = default_sources if sources.empty? && !draft[:sources].empty?
          target = target_offered?(draft[:target]) ? draft[:target] : default_target
          draft.merge(sources: sources, target: target)
        end

        def target_offered?(target)
          return show_until_float? if target == 'float'

          target > owned_shares && target_values(default_target).include?(target)
        end

        def draft_signature
          saved = corp_settings
          settings_part = saved ? "#{configured_sources.join(',')}|#{saved.until_condition}" : 'new'
          "#{@game.id}|#{@sender.id}|#{selected.id}|#{settings_part}|#{default_auto_pass?}|#{default_unconditional?}"
        end

        def default_sources
          offered = source_options.map { |source| source[:key] }
          if corp_settings
            saved = configured_sources & offered
            return saved unless saved.empty?
          end

          available = source_options.select { |source| source_available_now?(source[:key]) }.map { |source| source[:key] }
          first = available.first || offered.first
          first ? [first] : []
        end

        def default_target
          return corp_settings.until_condition if corp_settings
          return 'float' unless selected.floated?

          owned_shares + 1
        end

        def default_auto_pass?
          !!@settings&.auto_pass_after
        end

        def default_unconditional?
          !!@settings&.unconditional
        end

        def source_available_now?(source)
          case source
          when :market
            !@game.share_pool.shares_by_corporation[selected].empty?
          when :treasury
            !@game.buyable_treasury_shares(selected).empty?
          else
            selected.ipo_shares.any?(&:buyable)
          end
        end

        def target_values(condition)
          owned = owned_shares
          condition_value = condition == 'float' ? owned + 1 : condition.to_i
          available = source_options.sum { |source| source_share_count(source[:key]) }
          max_shares = [owned + available, condition_value].max
          values = ((owned + 1)..max_shares).to_a
          if condition != 'float' && condition_value.positive? && !values.include?(condition_value)
            values << condition_value
            values.sort!
          end
          values
        end

        def owned_shares
          @sender.num_shares_of(selected, ceil: false).to_i
        end

        def enable
          draft = current_draft
          return if draft[:sources].empty?

          process_action(
            Engine::Action::ProgramBuyShares.new(
              @sender,
              corporation: selected,
              until_condition: draft[:target],
              from_market: false,
              sources: draft[:sources],
              auto_pass_after: draft[:auto_pass],
              unconditional: draft[:unconditional],
            )
          )
        end

        def source_name(source)
          case source
          when :market
            'Market'
          when :treasury
            'Treasury'
          else
            @game.ipo_name(selected)
          end
        end

        def show_until_float?
          !selected.floated? || corp_settings&.until_condition == 'float'
        end

        def source_options
          configured = configured_sources || []
          options = []
          if selected.ipo_shares.empty? || selected.ipo_shares.any?(&:buyable) || configured.include?(:ipo)
            options << { key: :ipo, id: 'ipo', name: @game.ipo_name(selected) }
          end
          options << { key: :market, id: 'market', name: 'Market' }
          options << { key: :treasury, id: 'treasury', name: 'Treasury' } if treasury_allowed?
          options
        end

        def configured_sources
          return unless corp_settings

          sources = corp_settings.sources
          return sources.map(&:to_sym) if sources

          [corp_settings.from_market ? :market : :ipo]
        end

        def treasury_allowed?
          !selected.ipo_is_treasury? && @game.can_buy_treasury_shares?
        end

        def source_share_count(source)
          case source
          when :market
            @game.share_pool.shares_by_corporation[selected].size
          when :treasury
            @game.buyable_treasury_shares(selected).size
          else
            selected.ipo_shares.size
          end
        end

        def selected
          buyable.find { |corp| corp.id == @buy_corporation&.id } || @settings&.corporation || buyable.first
        end

        def corp_settings
          return unless selected == @settings&.corporation

          @settings
        end

        def buyable
          @game.corporations.select do |corp|
            corp.ipoed && (!corp.ipo_shares.empty? ||
                           !@game.share_pool.shares_by_corporation[corp].empty? ||
                           !@game.buyable_treasury_shares(corp).empty?)
          end
        end
      end
    end
  end
end
