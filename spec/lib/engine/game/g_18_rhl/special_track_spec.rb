# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Rhl::Step::SpecialTrack do
  let(:data) { JSON.parse(File.read(File.join(FIXTURES_DIR, '18Rhl', '18Rhl_game_end_bank.json'))) }
  let(:game) { Engine::Game.load(data, at_action: 125).maybe_raise! }
  let(:dee) { game.corporation_by_id('DEE') }
  let(:track) { game.round.steps.find { |step| step.is_a?(Engine::Game::G18Rhl::Step::Track) } }

  def lay_tile(entity, hex_id, tile)
    game.process_action(Engine::Action::LayTile.new(entity, hex: game.hex_by_id(hex_id), tile: tile, rotation: 0))
    expect(game.exception).to be_nil
  end

  def expect_normal_lay_and_token_available
    expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::Track)
    expect(game.round.actions_for(dee)).to include('lay_tile')

    hex = game.hex_by_id('D11')
    tile = track.upgradeable_tiles(dee, hex).first
    game.process_action(Engine::Action::LayTile.new(dee, hex: hex, tile: tile, rotation: tile.rotation))
    expect(game.exception).to be_nil
    expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::Token)
    expect(game.round.actions_for(dee)).to include('place_token')
  end

  def expect_no_further_actions
    expect(game.round.active_step).not_to be_a(Engine::Game::G18Rhl::Step::Track)
    expect(game.round.active_step).not_to be_a(Engine::Game::G18Rhl::Step::Token)
    expect(game.round.actions_for(dee)).not_to include('lay_tile')
    expect(game.round.actions_for(dee)).not_to include('place_token')
  end

  context 'Trajektanstalt' do
    let(:tjt) { game.company_by_id('Tjt') }

    it 'leaves the normal tile lay and token when its token is skipped' do
      lay_tile(tjt, 'D9', game.tile_by_id('X925-0'))
      expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::SpecialToken)
      expect(game.round.actions_for(dee)).to include('place_token', 'pass')
      game.process_action(Engine::Action::Pass.new(dee)).maybe_raise!

      expect_normal_lay_and_token_available
    end

    it 'forbids further track and token after placing its token' do
      lay_tile(tjt, 'D9', game.tile_by_id('X925-0'))
      city = game.hex_by_id('D9').tile.cities.find { |c| c.tokenable?(dee, free: false) }
      expect { game.process_action(Engine::Action::PlaceToken.new(dee, city: city, tokener: dee)) }
        .to change { dee.cash }.by(-60)
      expect(game.exception).to be_nil

      expect_no_further_actions
    end
  end

  context 'Konzession Essen-Osterath' do
    let(:keo) { game.company_by_id('KEO') }

    before { keo.owner = dee.player }

    it 'leaves the normal tile lay and token when its token is skipped' do
      lay_tile(keo, 'E8', game.osterath_tile)
      expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::SpecialToken)
      expect(game.round.actions_for(dee)).to include('place_token', 'pass')
      game.process_action(Engine::Action::Pass.new(dee)).maybe_raise!

      expect_normal_lay_and_token_available
    end

    it 'forbids further track and token after placing its token' do
      lay_tile(keo, 'E8', game.osterath_tile)
      city = game.hex_by_id('E8').tile.cities.first
      expect { game.process_action(Engine::Action::PlaceToken.new(dee, city: city, tokener: dee)) }
        .not_to(change { dee.cash })
      expect(game.exception).to be_nil

      expect_no_further_actions
    end
  end
end
