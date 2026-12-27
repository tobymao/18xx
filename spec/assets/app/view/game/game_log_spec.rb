# frozen_string_literal: true

require 'spec_helper'
require 'view/game/game_log'

describe View::Game::GameLog do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b], id: 1, seed: 1) }
  let(:component) { described_class.new(nil, game: game, user: nil, game_data: game_data, show_log: true, show_chat: true) }
  let(:game_data) { {} }

  before do
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      [tag, props, children]
    end
    allow(component).to receive(:store)
  end

  def texts(node)
    case node
    when String then [node]
    when Array then node.flat_map { |child| texts(child) }
    else []
    end
  end

  it 'dates and times the log from the action timestamps' do
    action = Engine::Action::Pass.new(game.players.first)
    action.created_at = Time.utc(2024, 1, 2, 15, 4).to_i
    game.process_action(action)

    rendered = texts(component.send(:render_log)).join

    expect(rendered).to include("-- #{Time.at(action.created_at).strftime('%F')} --")
    expect(rendered).to include("[#{Time.at(action.created_at).strftime('%R')}]")
  end

  context 'before any action exists' do
    let(:game_data) { { 'updated_at' => Time.utc(2024, 2, 3, 12, 34).to_i } }

    it 'takes the server time from the game data for the initial log entry' do
      rendered = texts(component.send(:render_log)).join

      expect(rendered).to include("-- #{Time.at(game_data['updated_at']).strftime('%F')} --")
      expect(rendered).to include("[#{Time.at(game_data['updated_at']).strftime('%R')}]")
    end
  end
end
