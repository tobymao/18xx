# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/user/reset_settings', :api do
  let(:kept_settings) { { 'consent' => true, 'verified' => true, 'admin' => true } }
  let(:custom_settings) do
    {
      'notifications' => 'webhook',
      'webhook' => 'custom',
      'webhook_url' => 'http://127.0.0.1:9/never',
      'webhook_user_id' => 'user123',
      'red_logo' => true,
      'bg' => '#123456',
      'white' => '#abcdef',
      'r0_color' => '#fedcba',
      'r0_width' => 12,
      'r0_dash' => '4 2',
      'show_stats' => true,
      'path_timeout' => 45,
      'is_async' => false,
    }
  end
  let(:user) do
    create_user('reset_settings_spec_user').tap do |record|
      record.settings.merge!(kept_settings, custom_settings)
      record.save
    end
  end

  it 'deletes saved settings but keeps consent and account flags' do
    status, body = post_as(user, '/api/user/reset_settings')

    expect(status).to eq(200)
    expect(body.dig('user', 'settings')).to eq(kept_settings)
    expect(user.reload.settings.to_h).to eq(kept_settings)
  end
end
