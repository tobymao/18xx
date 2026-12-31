# frozen_string_literal: true

require 'api_helper'

describe 'Game lists', :api do
  before do
    allow(Bus).to receive(:cache) { |_key, **_opts, &block| block.call }
  end

  let(:user) { create_user('game_list_spec_user') }
  let(:other) { create_user('game_list_spec_other') }
  let!(:joined) { create_game(other, players: [other, user], status: 'active') }
  let!(:owned) { create_game(user, players: [other]) }
  let!(:owned_and_joined) { create_game(user, players: [user, other], status: 'active') }
  let!(:unrelated) { create_game(other, status: 'active') }

  def ids(games)
    games.map { |game| game[:id] }
  end

  it 'shows the games a user joined or owns on their profile, newest first' do
    expect(ids(Game.profile_games(user))).to eq([owned_and_joined, owned, joined].map(&:id))
  end

  it "shows each of the user's games and other public games once on the home page" do
    listed = ids(Game.home_games(user))

    expect(listed).to include(*[joined, owned, owned_and_joined, unrelated].map(&:id))
    expect(listed).to eq(listed.uniq)
  end
end
