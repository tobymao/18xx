# frozen_string_literal: true

require 'api_helper'

describe 'Page theme colors', :api do
  let(:user) do
    user = create_user('theme_spec_user')
    user.settings['consent'] = true
    user.settings['bg'] = '#fff8e7'
    user.settings['font'] = '#1a2b3c'
    user.save
    user
  end

  def get_page(path, user: nil)
    headers = {}
    if user
      token = "#{user.name}-theme-token"
      Session.find_or_create(token: token, user_id: user.id)
      headers['HTTP_COOKIE'] = "auth_token=#{token}"
    end
    Rack::MockRequest.new(Api.app).get(path, headers)
  end

  it 'leaves the default theme to CSS for a logged out visitor' do
    body = get_page('/').body

    expect(body).to include('<html>')
    expect(body).to include("var colors = { bg: '--bg', font: '--font' };")
    expect(body).to include('root.style.setProperty(colors[key], value)')
  end

  it 'applies a logged in user theme before client code runs' do
    body = get_page('/login', user: user).body

    expect(body).to include('<html style="--bg: #fff8e7; --font: #1a2b3c">')
  end

  it 'does not let user colors break out of the style attribute' do
    user.settings['bg'] = '#fff" onload="alert(1)'
    user.settings['font'] = 'red; background: url(//evil)'
    user.save

    body = get_page('/', user: user).body

    expect(body[/<html[^>]*>/]).to eq('<html>')
    expect(body).not_to include('<html style=')
  end
end
