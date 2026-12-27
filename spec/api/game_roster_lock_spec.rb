# frozen_string_literal: true

require 'api_helper'

describe 'changing the players of a new game at the same time', :api, :commits do
  let(:users) { %w[owner first second].map { |name| create_user("roster_lock_#{name}") } }
  let(:owner) { users[0] }
  let(:first) { users[1] }
  let(:second) { users[2] }

  after { User.where(id: users.map(&:id)).delete }

  def waiting_for_lock(game)
    DB[:pg_locks].where(locktype: 'advisory', granted: false, objid: game.id).count
  end

  def post_while_locked(game, requests)
    threads = DB.with_advisory_lock(:action_lock, game.id) do
      started = requests.map { |user, route| Thread.new { post_as(user, "/api/game/#{game.id}/#{route}") } }
      deadline = Time.now + 10
      sleep(0.01) until waiting_for_lock(game) == requests.size || started.none?(&:alive?) || Time.now > deadline
      expect(waiting_for_lock(game)).to eq(requests.size)
      yield if block_given?
      started
    end
    threads.map(&:value)
  end

  it 'gives the last seat to only one of two players' do
    game = create_game(owner, max_players: 2)
    responses = post_while_locked(game, [[first, 'join'], [second, 'join']])

    expect(responses.map(&:first)).to contain_exactly(200, 400)
    expect(responses.map { |_, body| body['error'] }).to include('Cannot join game because it is full')
    expect(player_ids(game).size).to eq(2)
  end

  {
    'join' => 'Cannot join because game has started',
    'leave' => 'Cannot leave because game has started',
    'start' => 'Game has already started',
    'kick' => 'Game has already started',
    'player_order' => 'Game has already started',
    'delete' => 'Game has already started',
  }.each do |route, error|
    it "refuses #{route} when the game starts first" do
      game = create_game(owner, players: [owner, first])
      responses = post_while_locked(game, [[owner, route]]) { game.update(status: 'active') }

      expect(responses).to eq([[400, { 'error' => error }]])
      expect(player_ids(game)).to contain_exactly(owner.id, first.id)
    end
  end
end
