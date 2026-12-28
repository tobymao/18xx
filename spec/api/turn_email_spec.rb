# frozen_string_literal: true

require 'api_helper'

describe 'User#record_turn_email!', :api do
  let(:user) { create_user('turn_email_spec_user') }

  it 'updates only the email time, keeping account changes made after the user was loaded' do
    User[user.id].tap do |changed|
      changed[:password] = 'changed hash'
      changed.email = 'changed_turn_email@example.com'
      changed.settings.merge!('bg' => '#123456', 'email_sent' => 1)
      changed.save
    end

    user.record_turn_email!
    user.reload

    expect(user.password).to eq('changed hash')
    expect(user.email).to eq('changed_turn_email@example.com')
    expect(user.settings['bg']).to eq('#123456')
    expect(user.settings['email_sent']).to be_within(5).of(Time.now.to_i)
  end
end
