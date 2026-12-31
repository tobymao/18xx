# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18SJ::Game do
  describe 166_116 do
    it 'clears the graph when SJ tokens become passable for an E train' do
      game = fixture_at_action(661, clear_cache: true)
      corporation = game.round.current_entity
      game.graph_for_entity(corporation).connected_hexes(corporation)

      game.process_to_action(662)
      game.maybe_raise!

      expect(game.round.active_step).to be_a(Engine::Game::G18SJ::Step::Route)
      expect(game.round.active_step.available_hex(corporation, game.hex_by_id('F23'))).to be_truthy
    end
  end
end
