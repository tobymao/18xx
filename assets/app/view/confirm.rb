# frozen_string_literal: true

# backtick_javascript: true

module View
  class Confirm < Snabberb::Component
    # confirm_opts can be passed as a string which will default to yellow
    # if calling with a dictionary, you need to specify the skip or else
    # the opal compiler will remove the value
    # store(:confirm_opts, value = { message: 'test' }, skip: false)

    # This is almost the same as flash_opts but changing flash opts
    # twice from within the view and then from a callback causes the second
    # not to show
    needs :confirm_opts, default: {}, store: true

    def render
      @confirm_opts = { message: @confirm_opts } if @confirm_opts.is_a?(String)
      return h(:div) unless @confirm_opts&.any?

      persistent = @confirm_opts[:persistent]
      `setTimeout(function() { self['$store']('confirm_opts', Opal.hash()) }, 3000)` unless persistent

      cancel = -> { store(:confirm_opts, {}) }

      props = {
        style: {
          padding: '1em',
          position: 'fixed',
          cursor: persistent ? 'default' : 'pointer',
          top: '0',
          left: '0',
          width: '100%',
          zIndex: '10000',
          textAlign: 'center',
          backgroundColor: 'yellow',
          color: 'black',
        },
        on: persistent ? {} : { click: cancel },
      }

      complete = lambda do
        c = @confirm_opts[:click]
        store(:confirm_opts, {})
        c.call
      end

      button_style = { marginLeft: '1rem' }
      children = [
        @confirm_opts[:message],
        h(:button, { style: button_style, on: { click: complete } }, 'Confirm'),
      ]
      children << h(:button, { style: button_style, on: { click: cancel } }, 'Cancel') if persistent

      h(:div, props, children)
    end
  end
end
