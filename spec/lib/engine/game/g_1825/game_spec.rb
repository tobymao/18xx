# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1825::Game do
  describe 141_331 do
    it 'blocks laying a tile in a hex reserved for another corporation' do
      game = fixture_at_action(36, clear_cache: true)
      lnwr = game.corporation_by_id('LNWR')

      game.process_action(
        Engine::Action::LayTile.new(
          lnwr,
          tile: game.tile_by_id('8-1'),
          hex: game.hex_by_id('V18'),
          rotation: 2,
        ),
      )

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.exception.message).to eq('V18 is blocked by GWR')
    end
  end
end
