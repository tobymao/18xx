# frozen_string_literal: true

require 'spec_helper'
require 'lib/settings'
require 'view/user'

describe View::User do
  let(:component) { described_class.new(nil, type: :profile) }
  let(:form_params) do
    {
      name: 'Typed Name',
      email: 'typed@example.com',
      current_password: 'old-password',
      new_password: 'new-password',
      new_password_confirmation: 'new-password',
      notifications: 'webhook',
      webhook: 'custom',
      webhook_url: 'http://127.0.0.1:9/never',
      webhook_user_id: 'user123',
      show_stats: true,
      live: true,
    }
  end

  before do
    allow(component).to receive(:params).and_return(form_params)
    allow(component).to receive(:store)
  end

  it 'submits defaults without reading conditional fields or changing identity and password fields' do
    submitted = nil
    allow(component).to receive(:edit_user) do |params, &block|
      submitted = params
      block.call
    end

    expect(component).not_to receive(:input_elm)
    expect(component).not_to receive(:submit)

    component.reset_settings

    expect(submitted).to include(
      notifications: 'none',
      webhook: nil,
      webhook_url: nil,
      webhook_user_id: nil,
      red_logo: false,
      bg: Lib::Settings::SETTINGS[:bg],
      font: Lib::Settings::SETTINGS[:font],
      show_stats: true,
      live: true,
    )
    %i[name email current_password new_password new_password_confirmation].each do |key|
      expect(submitted).not_to have_key(key)
    end
    Lib::Hex::COLOR.each do |color, hex|
      expect(submitted[color]).to eq(hex)
    end
    Lib::Settings::ROUTE_COLORS.each_with_index do |hex, index|
      expect(submitted["r#{index}_color"]).to eq(hex.to_s)
      expect(submitted["r#{index}_width"]).to eq(8)
      expect(submitted["r#{index}_dash"]).to eq('0')
    end
    expect(component).to have_received(:store).with(:notifications, :none, skip: true)
    expect(component).to have_received(:store).with(:webhook, :slack, skip: true)
  end

  it 'does not update the stored values when the reset fails' do
    allow(component).to receive(:edit_user)

    component.reset_settings

    expect(component).not_to have_received(:store)
  end
end
