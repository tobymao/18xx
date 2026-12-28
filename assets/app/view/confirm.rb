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

      if persistent
        props[:key] = 'persistent_confirm'
        props[:hook] = {
          insert: ->(vnode) { add_dismiss_listeners(vnode) },
          destroy: ->(vnode) { remove_dismiss_listeners(vnode) },
        }
      end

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

    def add_dismiss_listeners(vnode)
      %x{
        var self = this;
        var elm = #{vnode}.elm;
        var controls = 'a, button, input, select, label, [style*="cursor: pointer"]';
        elm.dismiss = function(event) {
          if (event.type === 'click' && (elm.contains(event.target) || !event.target.closest(controls))) return;
          self.$store('confirm_opts', Opal.hash());
        };
        document.addEventListener('click', elm.dismiss, true);
        document.addEventListener('input', elm.dismiss, true);
        window.addEventListener('popstate', elm.dismiss);
      }
    end

    def remove_dismiss_listeners(vnode)
      %x{
        var elm = #{vnode}.elm;
        document.removeEventListener('click', elm.dismiss, true);
        document.removeEventListener('input', elm.dismiss, true);
        window.removeEventListener('popstate', elm.dismiss);
      }
    end
  end
end
