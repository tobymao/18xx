# frozen_string_literal: true

# backtick_javascript: true

require 'lib/storage'

module Lib
  class Connection
    def initialize(root)
      @root = root
      @queue = []
      start_message_bus
      warn_before_leaving
    end

    # rubocop:disable-next Lint/UnusedMethodArgument
    def subscribe(channel, message_id = -1, &block)
      unsubscribe(channel)

      %x{
        window.MessageBus.subscribe(#{channel}, function(data) {
          if (data['_client_id'] != MessageBus.clientId) {
            block.$call(Opal.Hash.$new(data))
          }
        }, message_id)
      }
    end

    def unsubscribe(channel)
      `window.MessageBus.unsubscribe(#{channel})`
    end

    def get(path, prefix = '/api', &block)
      send(path, 'GET', nil, prefix, block)
    end

    def post(path, data = {}, &block)
      send(path, 'POST', data, '/api', block)
    end

    def post_in_order(path, data)
      send_post = lambda do
        post(path, data) do |response|
          yield(response)
          @refused = response['error']
          post_next unless @refused
        end
      end
      @queue << send_post
      send_post.call if @queue.one?
    end

    def unsent_moves?
      @queue.size > 1 && !@refused
    end

    def safe_get(path, prefix = '/api', &block)
      get(path, prefix) do |data|
        if (error = data['error'])
          @root.store(:flash_opts, error)
        elsif block
          yield(data)
        end
      end
    end

    def safe_post(path, params = {}, &block)
      post(path, params) do |data|
        if (error = data['error'])
          @root.store(:flash_opts, error)
        elsif block
          yield(data)
        end
      end
    end

    private

    def post_next
      @queue.shift
      @queue.first&.call
    end

    def send(path, method, data, prefix, block) # rubocop:disable Lint/UnusedMethodArgument
      data = data&.merge(_client_id: `MessageBus.clientId`)

      %x{
        var payload = {
          method: #{method},
          headers: {
            'Content-Type': 'application/json',
          }
        }

        if (method == 'POST') {
          payload['body'] = JSON.stringify(#{data.to_n})
        }

        if (typeof fetch !== 'undefined') {
          fetch(#{prefix + path}, payload).then(res => {
            return res.text()
          }).then(data => {
            if (typeof block === 'function') {
              block(Opal.Hash.$new(JSON.parse(data)))
            }
          }).catch(error => {
            if (typeof block === 'function') {
              block(Opal.hash('error', JSON.stringify(error)))
            }
          })
        }
      }
    end

    def start_message_bus
      %x{
        window.MessageBus.start()
        window.MessageBus.callbackInterval = 1000
      }
    end

    def warn_before_leaving
      %x{
        window.addEventListener('beforeunload', event => {
          if (#{unsent_moves?}) event.preventDefault()
        })
      }
    end
  end
end
