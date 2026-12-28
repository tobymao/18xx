# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/user/edit', :api do
  let(:name) { 'reset_settings_spec_user' }
  let(:custom_settings) do
    {
      'consent' => true,
      'red_logo' => true,
      'bg' => '#123456',
      'font' => '#654321',
      'bg2' => '#111111',
      'font2' => '#222222',
      'your_turn' => '#333333',
      'hotseat_game' => '#444444',
      'white' => '#abcdef',
      'r0_color' => '#fedcba',
      'r0_width' => 12,
      'r0_dash' => '4 2',
      'show_stats' => true,
      'path_timeout' => 45,
      'invite_only' => true,
      'auto_routing' => true,
      'is_async' => false,
    }
  end
  let(:saved_settings) { {} }
  let!(:user) do
    create_user(name).tap do |record|
      record.settings.merge!(custom_settings.merge(saved_settings))
      record.save
    end
  end

  def reset_params
    params = {
      notifications: 'none',
      webhook: nil,
      webhook_url: nil,
      webhook_user_id: nil,
      red_logo: false,
      bg: '#ffffff',
      font: '#000000',
      bg2: '#d3d3d3',
      font2: '#000000',
      your_turn: Lib::Settings::YOUR_TURN_ORANGE,
      hotseat_game: Lib::Settings::HOTSEAT_VIOLET,
      show_stats: true,
      invite_only: true,
      auto_routing: true,
      live: true,
      async: false,
    }
    Lib::Hex::COLOR.each { |color, hex| params[color] = hex }
    Lib::Settings::ROUTE_COLORS.each_with_index do |hex, index|
      params["r#{index}_color"] = hex.to_s
      params["r#{index}_width"] = 8
      params["r#{index}_dash"] = '0'
    end
    params
  end

  def expected_defaults
    result = {
      'notifications' => 'none',
      'red_logo' => false,
      'bg' => '#ffffff',
      'font' => '#000000',
      'bg2' => '#d3d3d3',
      'font2' => '#000000',
      'your_turn' => Lib::Settings::YOUR_TURN_ORANGE,
      'hotseat_game' => Lib::Settings::HOTSEAT_VIOLET,
    }
    Lib::Hex::COLOR.each do |color, hex|
      result[color.to_s] = hex if User::SETTINGS.include?(color.to_s)
    end
    Lib::Settings::ROUTE_COLORS.each_with_index do |hex, index|
      result["r#{index}_color"] = hex.to_s
      result["r#{index}_width"] = 8
      result["r#{index}_dash"] = '0'
    end
    result
  end

  {
    'no webhook saved' => {},
    'email notifications' => { 'notifications' => 'email' },
    'notifications off with a saved webhook' => {
      'notifications' => 'none',
      'webhook' => 'custom',
      'webhook_url' => 'http://127.0.0.1:9/never',
      'webhook_user_id' => 'user123',
    },
    'the built-in Slack webhook' => {
      'notifications' => 'webhook',
      'webhook' => 'slack',
      'webhook_user_id' => 'U12345678',
    },
    'a custom webhook' => {
      'notifications' => 'webhook',
      'webhook' => 'custom',
      'webhook_url' => 'http://127.0.0.1:9/never',
      'webhook_user_id' => 'user123',
    },
  }.each do |description, settings|
    context "with #{description}" do
      let(:saved_settings) { settings }

      it 'saves the defaults and clears the webhook without touching anything else' do
        status, body = post_as(user, '/api/user/edit', **reset_params)

        expect(status).to eq(200)
        saved = body.dig('user', 'settings')
        expect(saved.slice(*expected_defaults.keys)).to eq(expected_defaults)
        expect(saved.keys).not_to include('webhook', 'webhook_url', 'webhook_user_id')
        expect(saved).to include(
          'consent' => true,
          'show_stats' => true,
          'path_timeout' => 45,
          'invite_only' => true,
          'auto_routing' => true,
          'is_async' => false,
        )

        record = user.reload
        expect(record.name).to eq(name)
        expect(record.email).to eq("#{name}@example.com")
        expect(record.password).to eq(user.password)
        expect(record.settings.keys).not_to include('webhook', 'webhook_url', 'webhook_user_id')
      end

      it 'can reset twice in a row' do
        expect(post_as(user, '/api/user/edit', **reset_params).first).to eq(200)
        status, = post_as(user, '/api/user/edit', **reset_params)

        expect(status).to eq(200)
        expect(user.reload.settings.keys).not_to include('webhook', 'webhook_url', 'webhook_user_id')
      end
    end
  end

  context 'with an ordinary save' do
    let(:saved_settings) do
      {
        'notifications' => 'webhook',
        'webhook' => 'slack',
        'webhook_user_id' => 'U12345678',
      }
    end

    it 'still rejects an empty webhook user id' do
      status, body = post_as(user, '/api/user/edit', notifications: 'webhook', webhook: 'slack',
                                                     webhook_user_id: '')

      expect(status).to eq(500)
      expect(body['error']).to include('Webhook ID may not be empty')
      expect(user.reload.settings['webhook_user_id']).to eq('U12345678')
    end

    it 'still rejects spaces in the webhook user id' do
      status, body = post_as(user, '/api/user/edit', notifications: 'webhook', webhook: 'custom',
                                                     webhook_url: 'http://127.0.0.1:9/never',
                                                     webhook_user_id: 'invalid id')

      expect(status).to eq(500)
      expect(body['error']).to include('Webhook ID may not contain spaces')
      expect(user.reload.settings['webhook_user_id']).to eq('U12345678')
    end
  end
end
