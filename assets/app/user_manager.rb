# frozen_string_literal: true

require 'lib/storage'

module UserManager
  def self.included(base)
    base.needs :user, default: nil, store: true
    base.needs :profile, default: nil, store: true
    base.needs :app_route, default: nil, store: true
    base.needs :flash_opts, default: {}, store: true
    base.needs :connection, default: nil, store: true
    base.needs :games, default: [], store: true
  end

  def create_user(params)
    @connection.safe_post('/user', params) do |data|
      if data['user']
        login_user(data)
      else
        store(:flash_opts, data['flash_opts'], skip: true) if data['flash_opts']
        store(:app_route, '/login')
      end
    end
  end

  def resend_verification(params)
    @connection.safe_post('/user/resend_verification', params) do
      store(:flash_opts, { message: 'Verification email sent — check your inbox.', color: 'lightgreen' }, skip: true)
    end
  end

  def edit_user(params, &block)
    @connection.safe_post('/user/edit', params) do |data|
      if data['user']
        store(:user, data['user'], skip: false)
        block&.call(data)
      end
      store(:flash_opts, data['flash_opts'], skip: false) if data['flash_opts']
    end
  end

  def login(params)
    @connection.safe_post('/user/login', params) do |data|
      login_user(data)
    end
  end

  def logout
    @connection.safe_post('/user/logout')
    invalidate_user
    store(:app_route, '/')
  end

  def delete_user(password = nil)
    @connection.safe_post('/user/delete', password: password) do
      invalidate_user
      store(:app_route, '/')
    end
  end

  def forgot(params)
    @connection.safe_post('/user/forgot', params) do |data|
      break unless data['result']

      store(:flash_opts, { message: 'Password reset sent!', color: 'lightgreen' }, skip: true)
      store(:app_route, '/')
    end
  end

  def reset(params)
    @connection.safe_post('/user/reset', params) do |data|
      store(:flash_opts, { message: 'Password reset!', color: 'lightgreen' }, skip: true)
      login_user(data)
    end
  end

  private

  def login_user(data)
    store(:user, data['user'], skip: true)
    store(:games, data['games'], skip: true)
    store(:app_route, '/')
  end

  def invalidate_user
    store(:user, nil, skip: true)
  end
end
