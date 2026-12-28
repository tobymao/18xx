# frozen_string_literal: true

require 'api_helper'

describe 'User#record_turn_email!', :api do
  let(:user) { create_user('turn_email_spec_user') }

  it 'keeps account changes made after the user was loaded' do
    User[user.id].tap do |changed|
      changed.password = 'new password'
      changed.email = 'changed_turn_email@example.com'
      changed.settings['bg'] = '#123456'
      changed.save
    end

    user.record_turn_email!
    saved = User[user.id]

    expect(Auth.password_match?(saved.password, 'new password')).to be(true)
    expect(saved.email).to eq('changed_turn_email@example.com')
    expect(saved.settings['bg']).to eq('#123456')
    expect(saved.settings['email_sent']).to be_within(5).of(Time.now.to_i)
  end

  it 'replaces the time of the previous email' do
    user.settings['email_sent'] = 1
    user.save

    user.record_turn_email!

    expect(User[user.id].settings['email_sent']).to be_within(5).of(Time.now.to_i)
  end
end
