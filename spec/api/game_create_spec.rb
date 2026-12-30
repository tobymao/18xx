# frozen_string_literal: true

require 'api_helper'

describe 'POST /api/game', :api do
  let(:owner) { create_user('game_create_spec_owner') }

  def post_game(params)
    post_as(owner, '/api/game', **params)
  end

  def valid_params(**overrides)
    {
      title: '1889',
      description: '',
      min_players: 2,
      max_players: 6,
    }.merge(overrides)
  end

  def expect_created(params, min_players:, max_players:)
    status, body = post_game(params)

    expect(status).to eq(200)
    expect(body['error']).to be_nil
    expect(body['min_players']).to eq(min_players)
    expect(body['max_players']).to eq(max_players)
    game = Game[body['id']]
    expect(game.min_players).to eq(min_players)
    expect(game.max_players).to eq(max_players)
  end

  def expect_refused(params)
    games = Game.where(user_id: owner.id)
    count = games.count
    status, body = post_game(params)

    expect(status).to eq(400)
    expect(body['error']).not_to be_empty
    expect(games.count).to eq(count)
  end

  it 'creates a game with counts within the title range' do
    expect_created(valid_params, min_players: 2, max_players: 6)
  end

  it 'creates a two-player 1825 game with no units selected' do
    params = valid_params(title: '1825', optional_rules: [], min_players: 2, max_players: 2)
    expect_created(params, min_players: 2, max_players: 2)
  end

  it 'refuses a maximum above the title range' do
    expect_refused(valid_params(max_players: 7))
  end

  it 'refuses a minimum below the title range' do
    expect_refused(valid_params(min_players: 1))
  end

  it 'refuses a minimum above the maximum' do
    expect_refused(valid_params(min_players: 5, max_players: 4))
  end

  it 'refuses an unknown title' do
    expect_refused(valid_params(title: 'Not A Title'))
  end
end
