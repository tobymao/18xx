# frozen_string_literal: true

require 'view/game/auto_action/base'

module View
  module Game
    module AutoAction
      class BuyShares < Base
        needs :buy_corporation, store: true, default: nil

        SOURCE_LABELS = ['First source', 'Second source', 'Third source'].freeze

        def name
          "Auto Buy Shares#{' (Enabled)' if @settings}"
        end

        def description
          'Deactivates when shares are sold or someone buys into your insecure corporations.'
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
          children.concat(render_sources(form))
          children.concat(render_target(form))
          children << render_auto_pass(form, @settings)

          subchildren = [render_button(@settings ? 'Update' : 'Enable') { enable(form) }]
          subchildren << render_disable if @settings
          children << h(:div, subchildren)

          children
        end

        def render_sources(form)
          options = source_options
          order = source_order
          labels = options.size == 1 ? ['Buy from'] : SOURCE_LABELS
          labels.first(options.size).each_with_index.map do |label, index|
            h(:div, [render_source_select(form, label, index, options, order[index])])
          end
        end

        def render_source_select(form, label, index, options, selected_key)
          values = []
          values << h(:option, { attrs: { value: '' } }, '(none)') if index.positive?
          options.each do |source|
            attrs = { value: source[:id] }
            attrs[:selected] = true if source[:key] == selected_key
            values << h(:option, { attrs: attrs }, source[:name])
          end

          render_input(label,
                       id: "source_#{index + 1}",
                       key: "#{selected.id}_source_#{index + 1}",
                       el: 'select',
                       children: values,
                       inputs: form)
        end

        def render_target(form)
          owned = @sender.num_shares_of(selected, ceil: false)
          condition = target_condition
          float_checked = show_until_float? && condition == 'float'
          shares_value = condition == 'float' ? owned + 1 : condition.to_i
          available = source_options.sum { |source| source_share_count(source[:key]) }
          max_shares = [owned + available, shares_value].max

          shares_input = render_input(
            'Until at',
            id: 'until_shares',
            type: :number,
            inputs: form,
            attrs: {
              min: owned,
              max: max_shares,
              value: shares_value,
              required: true,
            },
            input_style: { width: '5rem' },
            container_style: { margin: '0' },
          )
          children = []
          if show_until_float?
            children << h(:div, [render_input('Until float',
                                              id: 'float',
                                              type: 'radio',
                                              name: 'mode',
                                              inputs: form,
                                              attrs: {
                                                name: 'target_options',
                                                checked: float_checked,
                                              })])
          end
          children << h(:div, [render_input([shares_input, ' share(s)'],
                                            id: 'shares',
                                            type: 'radio',
                                            name: 'mode',
                                            inputs: form,
                                            attrs: {
                                              name: 'target_options',
                                              checked: !float_checked,
                                            })])
          children
        end

        def show_until_float?
          !selected.floated? || corp_settings&.until_condition == 'float'
        end

        def render_auto_pass(form, _settings)
          h(:div, [render_checkbox('Switch to auto-pass after successful completion.',
                                   'auto_pass_after',
                                   form,
                                   !!@settings&.auto_pass_after)])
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

        def enable(form)
          @settings = params(form)

          corporation = @game.corporation_by_id(@settings['corporation'])
          auto_pass_after = @settings['auto_pass_after']
          until_condition = @settings['float'] ? 'float' : @settings['until_shares'].to_i

          sources = []
          source_options.each_index do |index|
            value = @settings["source_#{index + 1}"]
            next if !value || value.empty?

            source = value.to_sym
            sources << source unless sources.include?(source)
          end
          if sources.empty?
            first_source = source_options.first
            default_source = source_order.first || (first_source ? first_source[:key] : nil)
            sources << default_source if default_source
          end

          process_action(
            Engine::Action::ProgramBuyShares.new(
              @sender,
              corporation: corporation,
              until_condition: until_condition,
              from_market: false,
              sources: sources,
              auto_pass_after: auto_pass_after,
            )
          )
        end

        def target_condition
          return corp_settings.until_condition if corp_settings
          return 'float' unless selected.floated?

          @sender.num_shares_of(selected, ceil: false) + 1
        end

        def source_options
          configured = configured_sources || []
          options = []
          if selected.ipo_shares.any?(&:buyable) || configured.include?(:ipo)
            options << { key: :ipo, id: 'ipo', name: @game.ipo_name(selected) }
          end
          if !@game.share_pool.shares_by_corporation[selected].empty? || configured.include?(:market)
            options << { key: :market, id: 'market', name: 'Market' }
          end
          if !@game.buyable_treasury_shares(selected).empty? || (configured.include?(:treasury) && treasury_allowed?)
            options << { key: :treasury, id: 'treasury', name: 'Treasury' }
          end
          options
        end

        def source_order
          configured = configured_sources
          return configured if configured

          options = source_options
          options.empty? ? [] : [options.first[:key]]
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
          @buy_corporation || @settings&.corporation || buyable.first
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
