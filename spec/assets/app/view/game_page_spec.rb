# frozen_string_literal: true

require 'spec_helper'
require 'assets'

describe 'View::GamePage' do
  it 'clears the selected company, corporation, and tile selector when loading another game' do
    script = <<~RUBY
      # backtick_javascript: true
      require 'app'
      require_tree 'engine/game/g_1889'
      `globalThis.URLSearchParams = function() { this.get = function() { return null } }`
      data = {
        'id' => 1,
        'title' => '1889',
        'players' => [{ 'id' => 1, 'name' => 'A' }, { 'id' => 2, 'name' => 'B' }],
        'settings' => { 'seed' => 1 },
        'actions' => [],
      }
      page = View::GamePage.new(nil, game_data: data, user: { 'id' => 1, 'name' => 'A' })
      page.send(:load_game)
      old_game = page.instance_variable_get(:@game)
      page.store[:selected_company] = old_game.companies.first
      page.store[:selected_corporation] = old_game.corporations.first
      page.store[:tile_selector] = Object.new
      page.store(:game_data, data.merge('id' => 2), skip: true)
      page.send(:load_game)
      [page.store[:selected_company], page.store[:selected_corporation], page.store[:tile_selector]].all?(&:nil?)
    RUBY
    result = Assets.new.context(['1889']).eval(Opal.compile(script))

    expect(result).to be(true)
  end

  it 'opens BG Stats from a notification only for players in the game with the setting on' do
    script = <<~RUBY
      # backtick_javascript: true
      require 'app'
      require_tree 'engine/game/g_1889'
      `globalThis.URLSearchParams = function() { this.get = function(key) { return key == 'bgstats' ? '1' : null } }`
      `window.location.replace = function() {}`
      data = {
        'id' => 1,
        'title' => '1889',
        'user' => { 'id' => 1, 'name' => 'A' },
        'players' => [{ 'id' => 1, 'name' => 'A' }, { 'id' => 2, 'name' => 'B' }],
        'actions' => [{ 'id' => 1, 'type' => 'end_game', 'entity' => 1, 'entity_type' => 'player' }],
        'result' => { '1' => 420, '2' => 420 },
      }
      player = { 'id' => 1, 'name' => 'A', 'settings' => { 'bg_stats' => true } }
      setting_off = player.merge('settings' => {})
      spectator = player.merge('id' => 3)
      logged_out = nil
      [player, setting_off, spectator, logged_out].map do |user|
        View::GamePage.html(game_data: data, user: user, app_route: '/game/1').include?('Opening BG Stats')
      end
    RUBY
    result = Assets.new.context(['1889']).eval(Opal.compile(script))

    expect(result).to eq([true, false, false, false])
  end
end
