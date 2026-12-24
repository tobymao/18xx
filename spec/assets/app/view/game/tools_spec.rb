# frozen_string_literal: true

require 'spec_helper'
require 'view/game/tools'

describe View::Game::Tools do
  def confirm_end_game(game, user: { 'id' => 0, 'name' => 'You' }, mode: :hotseat)
    component = described_class.new(
      nil,
      game: game,
      game_data: { mode: mode, user: user },
      user: user,
      app_route: '/hotseat/test',
    )
    actions = []
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      if !children && !props.is_a?(Hash)
        children = props
        props = {}
      end
      [tag, props, children]
    end
    allow(component).to receive(:store) do |key, value, _skip = false|
      component.instance_variable_set("@#{key}", value) unless key.nil?
      value
    end
    allow(component).to receive(:update)
    allow(component).to receive(:process_action) do |action|
      actions << action
      game.process_action(action).maybe_raise!
    end

    component.instance_variable_set(:@confirm_endgame, true)
    button = component.end_game[2].find { |node| node[0] == :button && node[2] == 'Confirm End Game' }
    button[1][:on][:click].call

    actions.first
  end

  it 'ends an 18OE Fast Start game as the owning player' do
    game = Engine::Game::G18OE::Game.new(%w[a b c], seed: 1, optional_rules: [:fast_start])
    company = game.current_entity
    player = company.owner

    expect(company).to be_company
    action = confirm_end_game(game)

    expect(action).to be_a(Engine::Action::EndGame)
    expect(action.entity).to eq(player)
    expect(game.finished).to be true
    expect(game.log.map(&:message)).to include("Game ended manually by #{player.name}")
  end

  it 'ends a stock round game as the acting player' do
    game = Engine::Game::G1889::Game.new(%w[a b c], seed: 1)
    player = game.current_entity

    expect(player).to be_player
    action = confirm_end_game(game)

    expect(action.entity).to eq(player)
    expect(game.finished).to be true
    expect(game.log.map(&:message)).to include("Game ended manually by #{player.name}")
  end

  it 'ends an operating round game as the corporation owner' do
    game = Engine::Game.load('public/fixtures/1889/314.json', at_action: 49, strict: true).maybe_raise!
    corporation = game.current_entity
    player = corporation.player

    expect(corporation).to be_corporation
    action = confirm_end_game(game)

    expect(action.entity).to eq(player)
    expect(game.finished).to be true
    expect(game.log.map(&:message)).to include("Game ended manually by #{player.name}")
  end

  it 'still ends an online game as the signed-in player' do
    game = Engine::Game.load('public/fixtures/1889/314.json', at_action: 49, strict: true).maybe_raise!
    user = { 'id' => 2, 'name' => 'Player 2' }
    action = confirm_end_game(game, user: user, mode: :online)

    expect(action.entity.name).to eq('Player 2')
    expect(game.finished).to be true
    expect(game.log.map(&:message)).to include('Game ended manually by Player 2')
  end

  it 'ends for an acting entity with no player as a game player' do
    [nil, :bank, :share_pool].each do |owner_type|
      game = Engine::Game::G18OE::Game.new(%w[a b c], seed: 1, optional_rules: [:fast_start])
      company = game.current_entity
      company.owner =
        case owner_type
        when :bank then game.bank
        when :share_pool then game.share_pool
        end

      action = confirm_end_game(game)

      expect(action.entity).to eq(game.players.first)
      expect(game.finished).to be true
      expect(game.log.map(&:message)).to include("Game ended manually by #{game.players.first.name}")
    end
  end
end
