# frozen_string_literal: true

require 'spec_helper'
require 'view/game/tools'

describe View::Game::Tools do
  it 'ends a hotseat game as a player when a company is acting' do
    game = Engine::Game::G18OE::Game.new(%w[a b c], seed: 1, optional_rules: [:fast_start])
    component = described_class.new(nil, game: game, user: nil, app_route: '/hotseat/1', confirm_endgame: true)
    buttons = {}
    allow(component).to receive(:h) { |_tag, props, text| buttons[text] = props }
    allow(component).to receive(:store)
    allow(component).to receive(:process_action) { |action| game.process_action(action).maybe_raise! }

    component.end_game
    buttons['Confirm End Game'][:on][:click].call

    expect(game.log.map(&:message)).to include('Game ended manually by a')
  end
end
