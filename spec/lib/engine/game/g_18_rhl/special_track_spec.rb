# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Rhl::Step::SpecialTrack do
  let(:data) { JSON.parse(File.read(File.join(FIXTURES_DIR, '18Rhl', '18Rhl_game_end_bank.json'))) }
  let(:game) { Engine::Game.load(data, at_action: 125).maybe_raise! }
  let(:dee) { game.corporation_by_id('DEE') }

  def process(action)
    game.process_action(action).maybe_raise!
  end

  def lay_tile(entity, hex_id, tile)
    process(Engine::Action::LayTile.new(entity, hex: game.hex_by_id(hex_id), tile: tile, rotation: tile.rotation))
  end

  def lay_normal_tile
    lay_tile(dee, 'D11', game.round.active_step.upgradeable_tiles(dee, game.hex_by_id('D11')).first)
  end

  lays = {
    'Tjt' => { hex_id: 'D9', tile_id: 'X925-0', token_cost: 60 },
    'KEO' => { hex_id: 'E8', tile_id: '935-0', token_cost: 0 },
  }

  lays.each do |company_id, lay|
    describe company_id do
      let(:company) { game.company_by_id(company_id) }
      let(:tile) { game.tile_by_id(lay[:tile_id]) }

      before { company.owner = dee.player }

      it 'keeps the normal tile lay and token when its token is skipped' do
        lay_tile(company, lay[:hex_id], tile)
        process(Engine::Action::Pass.new(dee))
        expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::Track)

        lay_normal_tile
        expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::Token)
      end

      it 'can be used after the normal tile lay' do
        lay_normal_tile
        lay_tile(company, lay[:hex_id], tile)
        process(Engine::Action::Pass.new(dee))
        expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::Token)
      end

      it 'forbids the normal tile lay and token after placing its token' do
        lay_tile(company, lay[:hex_id], tile)
        city = game.hex_by_id(lay[:hex_id]).tile.cities.find { |c| c.tokenable?(dee, free: true) }
        expect { process(Engine::Action::PlaceToken.new(dee, city: city, slot: 0)) }
          .to change(dee, :cash).by(-lay[:token_cost])
        expect(game.round.active_step).to be_a(Engine::Step::Route)
      end
    end
  end

  { 'Tjt' => 'KEO', 'KEO' => 'Tjt' }.each do |first_id, second_id|
    it "offers #{second_id} only after the token of #{first_id} is resolved" do
      first, second = [first_id, second_id].map { |id| game.company_by_id(id) }
      [first, second].each { |company| company.owner = dee.player }

      lay_tile(first, lays[first_id][:hex_id], game.tile_by_id(lays[first_id][:tile_id]))
      expect(game.round.actions_for(second)).to be_empty

      process(Engine::Action::Pass.new(dee))
      lay_tile(second, lays[second_id][:hex_id], game.tile_by_id(lays[second_id][:tile_id]))
      expect(game.round.active_step).to be_a(Engine::Game::G18Rhl::Step::SpecialToken)
    end
  end
end
