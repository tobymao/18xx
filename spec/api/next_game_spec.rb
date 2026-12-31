# frozen_string_literal: true

require 'api_helper'

describe 'GET /game/next', :api do
  let(:user) { create_user('next_game_spec_user') }
  let(:opponent) { create_user('next_game_spec_opponent') }

  # Each action is [player, hours ago, action].
  def create_active_game(*actions, acting: user, **params)
    game = create_game(user, players: [user, opponent], status: 'active', acting: [acting.id], **params)
    actions.each.with_index(1) do |(player, hours_ago, action), id|
      Action.create(game: game, user: player, action_id: id, action: action, created_at: Time.now - (hours_ago * 3600))
    end
    game
  end

  def next_path(from: nil)
    token = "#{user.name}-token"
    Session.find_or_create(token: token, user_id: user.id)
    response = Rack::MockRequest.new(Api.app).get(
      "/game/next#{"?from=#{from.id}" if from}",
      'HTTP_COOKIE' => "auth_token=#{token}",
    )
    expect(response.status).to eq(302)
    response['Location']
  end

  it 'opens the game where another player acted longest ago' do
    longest = create_active_game([opponent, 3, { type: 'pass' }], [user, 1, { type: 'pass' }])
    create_active_game([opponent, 2, { type: 'pass' }])

    expect(next_path).to eq("/game/#{longest.id}")
  end

  it 'skips the current game, and goes home when no other game is waiting' do
    current = create_active_game([opponent, 3, { type: 'pass' }])
    expect(next_path(from: current)).to eq('/')

    other = create_active_game
    expect(next_path(from: current)).to eq("/game/#{other.id}")
  end

  it 'ignores finished games and games waiting on someone else' do
    create_active_game([opponent, 3, { type: 'pass' }], status: 'finished', finished_at: Time.now)
    create_active_game([opponent, 3, { type: 'pass' }], acting: opponent)

    expect(next_path).to eq('/')
  end

  %w[message program_share_pass].each do |type|
    it "restarts the wait after a #{type} action only when it carries auto actions" do
      auto_actions = [{ type: 'pass' }]
      create_active_game([opponent, 4, { type: 'pass' }], [opponent, 1, { type: type, auto_actions: auto_actions }])
      create_active_game([opponent, 2, { type: 'pass' }])
      longest = create_active_game([opponent, 3, { type: 'pass' }], [opponent, 1, { type: type }])

      expect(next_path).to eq("/game/#{longest.id}")
    end
  end
end
