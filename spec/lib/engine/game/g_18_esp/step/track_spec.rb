# frozen_string_literal: true

require 'spec_helper'

# fixture_at_action derives the game title from the outermost describe class (.title),
# so this spec must be rooted at the Game class rather than the Step class.
describe Engine::Game::G18ESP::Game do
  describe '18ESP_destination_token_release' do
    # Live-game repro: AVT lays tile at L22 connecting destination.
    # CDC (before Track in step order) auto-processes destination_connection
    # during strict loading. goal_reached! releases a blocked token.
    # Bug: without graph clear in CDC, can_token? returns stale false,
    # Track gets skipped, and place_token is lost.
    let(:game) { fixture_at_action(665) }
    let(:step) { game.round.steps.find { |s| s.is_a?(Engine::Game::G18ESP::Step::Track) } }
    let(:avt) { game.corporation_by_id('AVT') }

    it 'offers place_token after CDC processes destination_connection' do
      # CDC already processed destination_connection during fixture loading (strict: true → loading=false)
      expect(avt.destination_connected?).to eq(true)

      # The token released by goal_reached! must be visible
      expect(avt.tokens_by_type).not_to be_empty

      # Track must offer place_token (graph cache was cleared by CDC fix)
      expect(step.actions(avt)).to include('place_token')
    end
  end
end
