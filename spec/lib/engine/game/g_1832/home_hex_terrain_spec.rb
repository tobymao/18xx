# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:acl) { game.corporation_by_id('ACL') }
    let(:salr) { game.corporation_by_id('SALR') }
    let(:charleston) { game.hex_by_id('G17') }
    let(:savannah) { game.hex_by_id('H16') }

    def cost(corporation, hex)
      game.tile_cost_with_discount(
        hex.tile, hex, corporation, corporation, game.upgrade_cost(hex.tile, hex, corporation, corporation)
      )
    end

    describe 'terrain cost on a home hex' do
      it 'is waived for the corporation whose home it is' do
        expect(charleston.tile.upgrades.sum(&:cost)).to eq(60)
        expect(cost(acl, charleston)).to eq(0)
      end

      it 'is waived on every home hex that has terrain' do
        %w[ACL CG SOU].each do |id|
          corporation = game.corporation_by_id(id)
          hex = game.hex_by_id(corporation.coordinates)

          expect(hex.tile.upgrades.sum(&:cost)).to be_positive
          expect(cost(corporation, hex)).to eq(0)
        end
      end

      it 'is charged to another corporation' do
        expect(cost(salr, charleston)).to eq(60)
      end

      it 'is charged on the home hex of another corporation' do
        expect(cost(acl, savannah)).to eq(60)
      end

      describe 'laying a tile' do
        let(:tile) { game.tiles.find { |t| t.color == :yellow && t.cities.size == 1 && t.paths.size == 2 } }
        let(:step) { game.round.steps.find { |s| s.is_a?(Game::G1832::Step::Track) } }

        before do
          game.send(:next_round!)
          game.par_corporation(acl, game.stock_market.par_prices.find { |p| p.price == 100 })
          acl.ipoed = true
          acl.floated = true
          game.bank.spend(1000, acl)
          charleston.tile.cities.first.place_token(acl, acl.tokens.first, free: true)
          game.instance_variable_set(:@round, game.send(:new_operating_round))
        end

        it 'does not take the terrain cost from the corporation' do
          cash = acl.cash

          step.lay_tile(Action::LayTile.new(acl, tile: tile, hex: charleston, rotation: 0))

          expect(charleston.tile).to eq(tile)
          expect(acl.cash).to eq(cash)
        end

        it 'tells the players the terrain cost is waived' do
          step.lay_tile(Action::LayTile.new(acl, tile: tile, hex: charleston, rotation: 0))

          expect(game.log.map(&:message)).to include('ACL lays track on its home hex, so the $60 terrain cost is waived')
        end

        it 'takes the terrain cost from another corporation laying there' do
          cg = game.corporation_by_id('CG')
          game.par_corporation(cg, game.stock_market.par_prices.find { |p| p.price == 100 })
          cg.ipoed = true
          cg.floated = true
          game.bank.spend(1000, cg)
          game.round.instance_variable_set(:@entities, [cg])
          allow(step).to receive(:legal_tile_rotation?).and_return(true)
          cash = cg.cash

          step.lay_tile(Action::LayTile.new(cg, tile: tile, hex: charleston, rotation: 0))

          expect(charleston.tile).to eq(tile)
          expect(cg.cash).to eq(cash - 60)
          expect(game.log.map(&:message).grep(/terrain cost is waived/)).to be_empty
        end

        it 'charges no terrain cost to upgrade the tile afterwards' do
          step.lay_tile(Action::LayTile.new(acl, tile: tile, hex: charleston, rotation: 0))

          expect(charleston.tile.upgrades).to be_empty
          expect(game.upgrade_cost(charleston.tile, charleston, salr, salr)).to eq(0)
        end
      end
    end
  end
end
