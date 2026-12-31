# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1825::Game do
  it 'does not carry reserved hexes over to games with other units or variants' do
    players = %w[a b c]
    described_class.new(players, optional_rules: %i[unit_12 db2])
    midland = described_class.new(players, optional_rules: [:unit_2]).corporation_by_id('MR')
    secr = described_class.new(players, optional_rules: [:unit_1]).corporation_by_id('SECR')

    expect(midland.abilities.flat_map(&:hexes).map(&:id)).to eq(['Q15'])
    expect(secr.abilities).to be_empty
  end

  describe 141_331 do
    it 'blocks LNWR from a hex reserved for Midland' do
      game = fixture_at_action(193, clear_cache: true)
      lnwr = game.corporation_by_id('LNWR')
      q15 = game.hex_by_id('Q15')

      game.process_action(
        Engine::Action::LayTile.new(
          lnwr,
          tile: game.tiles.find { |t| t.name == '5' },
          hex: q15,
          rotation: 3,
        ),
      )

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.exception.message).to eq('Q15 is blocked by MR')
      expect(game.round.active_step.available_hex(lnwr, q15)).to be_falsey
    end

    it 'allows another corporation to upgrade a reserved hex after its owner lays there' do
      game = fixture_at_action(294, clear_cache: true)
      gwr = game.corporation_by_id('GWR')
      u17 = game.hex_by_id('U17')

      game.process_action(
        Engine::Action::LayTile.new(
          gwr,
          tile: game.tile_by_id('25-0'),
          hex: u17,
          rotation: 4,
        ),
      )

      expect(game.exception).to be_nil
      expect(u17.tile.name).to eq('25')
    end
  end

  describe '1825_game_end_bank' do
    it 'blocks LSWR from a hex reserved for SECR' do
      game = fixture_at_action(295, clear_cache: true)
      lswr = game.corporation_by_id('LSWR')
      w21 = game.hex_by_id('W21')

      expect(game.round.active_step.available_hex(lswr, w21)).to be_falsey

      game.process_action(
        Engine::Action::LayTile.new(
          lswr,
          tile: game.tiles.find { |t| t.name == '9' },
          hex: w21,
          rotation: 1,
        ),
      )

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.exception.message).to eq('W21 is blocked by SECR')
    end

    it 'lets GWR lay its reserved hex and ends the reservation' do
      game = fixture_at_action(39, clear_cache: true)
      gwr = game.corporation_by_id('GWR')
      v18 = game.hex_by_id('V18')

      game.process_action(
        Engine::Action::LayTile.new(
          gwr,
          tile: game.tile_by_id('9-1'),
          hex: v18,
          rotation: 1,
        ),
      )

      expect(game.exception).to be_nil
      expect(v18.tile.color).to eq(:yellow)
      expect(game.round.active_step.ability_blocking_hex(game.corporation_by_id('LSWR'), v18)).to be_nil
    end
  end
end
