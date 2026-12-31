# frozen_string_literal: true

require 'api_helper'

describe 'Taken user names and emails', :api do
  let!(:user) { create_user('Taken_Spec_User') }

  def sign_up(name:, email:)
    allow(DisposableEmail).to receive(:mx_blocked?).and_return(false)
    allow(Api::ASSETS).to receive(:html).and_return('')
    allow_any_instance_of(Api).to receive(:verify_turnstile!)
    response = Rack::MockRequest.new(Api.app).post(
      '/api/user',
      'CONTENT_TYPE' => 'application/json',
      :input => JSON.generate(name: name, email: email, password: 'password'),
    )
    JSON.parse(response.body)
  end

  %w[Taken_Spec_User TAKEN_SPEC_USER].each do |name|
    it "refuses a signup as #{name}" do
      expect(sign_up(name: name, email: 'fresh_spec_user@example.com')).to eq('error' => 'name is already registered')
    end
  end

  it 'refuses a signup with a taken email in other capitals' do
    expect(sign_up(name: 'fresh_spec_user', email: 'TAKEN_spec_user@example.com')).to eq('error' => 'email is already registered')
  end

  it 'accepts a signup with a new name and email' do
    expect(sign_up(name: 'fresh_spec_user', email: 'fresh_spec_user@example.com')).to include('flash_opts')
    expect(User.first(name: 'fresh_spec_user')).not_to be_nil
  end

  it "refuses renaming to another user's name in other capitals" do
    _, body = post_as(create_user('other_spec_user'), '/api/user/edit', name: 'taken_SPEC_user')

    expect(body).to eq('error' => 'name is already registered')
  end

  it 'lets a user change the capitals in their own name' do
    status, = post_as(user, '/api/user/edit', name: 'TAKEN_spec_USER')

    expect(status).to eq(200)
    expect(user.reload.name).to eq('TAKEN_spec_USER')
  end
end
