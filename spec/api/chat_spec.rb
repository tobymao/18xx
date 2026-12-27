# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/chat', :api do
  let(:user) { create_user('chat_spec_user') }

  it 'stamps the message with the server time for the sender and everyone else' do
    sent = {}
    allow(MessageBus).to receive(:publish) { |channel, data| sent[channel] = data }
    now = Time.now.to_i

    status, body = post_as(user, '/api/chat', message: 'hello')

    expect(status).to eq(200)
    expect(body['created_at']).to be_within(5).of(now)
    expect(sent['/chat']).to include(created_at: body['created_at'], message: 'hello')
  end
end
