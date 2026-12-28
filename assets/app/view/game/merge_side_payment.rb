# frozen_string_literal: true

module View
  module Game
    class MergeSidePayment < Snabberb::Component
      needs :game
      needs :step
      needs :corporation
      needs :target
      needs :merge_terms, default: nil, store: true
      needs :merge_side_payer, default: nil, store: true

      def render
        children = @target && @step.merge_payment?(@corporation, @target) ? render_inputs : []
        h(:div, { style: { display: 'flex', alignItems: 'center', gap: '0.5rem', minHeight: '1.8rem' } }, children)
      end

      def render_inputs
        payers = @step.merge_payers(@corporation, @target)
        payer = chosen_payer
        choose = lambda do |event|
          value = Native(event)['target']['value']
          store(:merge_terms, nil, skip: true)
          store(:merge_side_payer, [@target, @step.merge_actor, payers.find { |player| player.id.to_s == value }])
        end
        options = [h(:option, { attrs: { value: '' }, props: { selected: !payer } }, 'No payment')]
        payers.each do |player|
          payee = payers.find { |other| other != player }
          options << h(:option, { attrs: { value: player.id }, props: { selected: player == payer } },
                       "#{player.name} pays #{payee.name}")
        end
        select = h(:select, { key: "merge-payer-#{@target.id}", style: { margin: '0' }, on: { change: choose } }, options)
        children = [h(:label, 'Side payment'), select]
        return children unless payer

        children << render_price_input(payer)
        children << h(:span, { style: { opacity: '0.6' } }, "max #{@game.format_currency(payer.cash)}")
      end

      def render_price_input(payer)
        enter = lambda do |event|
          price = Native(event)['target']['value'].to_i
          store(:merge_terms, price.positive? ? [@target, { price: price, payer: payer }] : nil, skip: true)
        end
        h(:input, {
            key: "merge-price-#{@target.id}-#{payer.id}",
            style: { width: '5rem', margin: '0' },
            attrs: { type: 'number', min: 1, max: payer.cash, step: 1, placeholder: 'amount' },
            props: { value: entered_price(payer) },
            on: { input: enter },
          })
      end

      def chosen_payer
        chosen_for, actor, payer = @merge_side_payer
        payer if chosen_for == @target && actor == @step.merge_actor
      end

      def entered_price(payer)
        entered_for, terms = @merge_terms
        entered_for == @target && terms[:payer] == payer ? terms[:price].to_s : ''
      end
    end
  end
end
