# frozen_string_literal: true

require 'spec_helper'
require 'assets'

describe 'View::User' do
  def submitted?(type:, webhook:, user_id:, webhook_url: nil)
    script = <<~RUBY
      # backtick_javascript: true
      require 'app'
      form = View::User.new(nil, type: #{type.inspect}, notifications: 'webhook', webhook: #{webhook.inspect})
      values = { webhook_user_id: #{user_id.inspect}, webhook_url: #{webhook_url.inspect} }.compact
      inputs = values.transform_values { |value| `{ elm: { value: value } }` }
      form.instance_variable_set(:@inputs, inputs)
      submitted = false
      form.define_singleton_method(:store) { |*_args| nil }
      form.define_singleton_method(:create_user) { |_params| submitted = true }
      form.define_singleton_method(:edit_user) { |_params| submitted = true }
      `globalThis.setTimeout = function() {}`
      form.submit
      submitted
    RUBY
    Assets.new.context(['1889']).eval(Opal.compile(script))
  end

  %i[signup profile].each do |type|
    describe "#{type} webhook user ID" do
      it 'rejects a username for the 18oggs Slack webhook' do
        expect(submitted?(type: type, webhook: 'slack', user_id: '@jsmith')).to be(false)
      end

      it 'accepts a member ID for the 18oggs Slack webhook' do
        expect(submitted?(type: type, webhook: 'slack', user_id: 'U012AB3CD')).to be(true)
      end

      it 'rejects a username for a custom Discord webhook' do
        url = 'https://discord.com/api/webhooks/1/token'
        expect(submitted?(type: type, webhook: 'custom', webhook_url: url, user_id: 'jsmith')).to be(false)
      end

      it 'accepts any ID for an unrecognized custom webhook' do
        url = 'https://example.com/hook'
        expect(submitted?(type: type, webhook: 'custom', webhook_url: url, user_id: 'jsmith')).to be(true)
      end
    end
  end
end
