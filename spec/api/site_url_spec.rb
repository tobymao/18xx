# frozen_string_literal: true

require 'api_helper'

describe 'The link in a password reset email', :api do
  let(:user) { create_user('site_url_spec_user') }

  def request_reset(headers)
    allow_any_instance_of(Api).to receive(:verify_turnstile!)
    Rack::MockRequest.new(Api.app).post('/api/user/forgot', params: { email: user.email }, **headers)
  end

  it 'stays on the site in production when the request forges its host' do
    stub_const('PRODUCTION', true)
    expect(Api::ASSETS).to receive(:html).with(anything, hash_including(base_url: 'https://18xx.games'))

    request_reset('HTTP_X_FORWARDED_HOST' => 'evil.example')
  end

  it 'follows the host of the request in development' do
    expect(Api::ASSETS).to receive(:html).with(anything, hash_including(base_url: 'http://localhost:9292'))

    request_reset('HTTP_HOST' => 'localhost:9292')
  end
end
