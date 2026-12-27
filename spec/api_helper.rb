# frozen_string_literal: true

require 'spec_helper'

API_SPECS = !(ENV['APP_DATABASE_URL'] || ENV.fetch('DATABASE_URL', nil)).to_s.empty? && ENV['RACK_ENV'] != 'production'

if API_SPECS
  require 'rack'
  require 'message_bus'
  MessageBus.off

  require_relative '../api'
  Api::API_LOGGER.level = Logger::FATAL
end

module ApiHelper
  def self.password_hash
    @password_hash ||= Argon2::Password.create('password')
  end

  def create_user(name)
    user = User.new(name: name, email: "#{name}@example.com", settings: {})
    user[:password] = ApiHelper.password_hash
    user.save
  end

  def create_game(owner, players: [owner], **params)
    game = Game.create(
      user: owner,
      title: '1889',
      description: '',
      min_players: 2,
      max_players: 6,
      round: 'Unstarted',
      settings: { seed: 1 },
      **params,
    )
    players.each { |player| GameUser.create(game: game, user: player) }
    game
  end

  def player_ids(game)
    game.players(reload: true).map(&:id)
  end

  def post_as(user, path, **params)
    token = "#{user.name}-token"
    Session.find_or_create(token: token, user_id: user.id)
    response = Rack::MockRequest.new(Api.app).post(
      path,
      'CONTENT_TYPE' => 'application/json',
      'HTTP_COOKIE' => "auth_token=#{token}",
      :input => JSON.generate(params),
    )
    [response.status, JSON.parse(response.body)]
  end
end

RSpec.configure do |config|
  config.include ApiHelper, :api
  config.before(:each, :api) { skip 'needs DATABASE_URL' unless API_SPECS }
  config.around(:each, :api) do |example|
    next example.run if !API_SPECS || example.metadata[:commits]

    DB.transaction(rollback: :always, auto_savepoint: true) { example.run }
  end
end
