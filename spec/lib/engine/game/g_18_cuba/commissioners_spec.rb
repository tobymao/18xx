# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

module Engine
  module Game
    module G18Cuba
      describe Game do
        include G18CubaSpecHelpers

        let(:players) { %w[a b c] }
        let(:game) { Engine::Game::G18Cuba::Game.new(players) }
        let(:player) { game.players.first }
        let(:ju) { game.corporation_by_id('JU') }
        let(:ms) { game.corporation_by_id('MS') }
        let(:c1) { game.company_by_id('C1') }
        let(:c2) { game.company_by_id('C2') }

        def win_auction(company)
          until company.owner
            step = game.round.active_step
            if step.bids[company].empty? || game.current_entity == player
              act(Action::Bid, company: company, price: step.min_bid(company))
            else
              act(Action::Pass)
            end
          end
        end

        def lay_tile(entity, tile_name, hex_id, rotation)
          hex = game.hex_by_id(hex_id)
          tile = game.round.step_for(entity, 'lay_tile').potential_tiles(entity, hex).find { |t| t.name == tile_name }
          act(Action::LayTile, entity, tile: tile, hex: hex, rotation: rotation)
        end

        def advance_to_track(corporation)
          act(Action::Pass) until game.current_entity == corporation && game.round.active_step.is_a?(G18Cuba::Step::Track)
        end

        def usable?(company)
          !game.round.actions_for(company).empty?
        end

        it 'lays one extra tile per turn with a yellow commissioner and pays the funding to the player' do
          [c1, c2].each { |company| win_auction(company) }
          expect([c1, c2].map(&:owner)).to all(eq(player))
          float_minor!(ju, player, hex_id: 'C4')
          advance_to_track(ju)

          lay_tile(ju, 'L52', 'C4', 5)
          expect([c1, c2]).to all(satisfy { |company| usable?(company) })

          player_cash = player.cash
          treasury = ju.cash
          lay_tile(c1, 'L50', 'D5', 2)

          expect(game.hex_by_id('D5').tile.name).to eq('L50')
          expect(player.cash).to eq(player_cash + 30)
          expect(ju.cash).to eq(treasury)
          expect(c1).to be_closed
          expect(usable?(c2)).to be(false)
          expect(game.round.active_step).not_to be_a(G18Cuba::Step::Track)
        end

        it 'ends the track step when the remaining commissioner has no legal tile' do
          act(Action::Pass)
          act(Action::Bid, company: c1, price: 0)
          act(Action::Pass) until c1.owner
          win_auction(c2)
          float_minor!(ju, player, hex_id: 'C4')
          advance_to_track(ju)

          lay_tile(ju, 'L52', 'C4', 5)

          expect(c2.owner).to eq(player)
          expect(game.round.active_step).not_to be_a(G18Cuba::Step::Track)
        end

        it 'lets the same player use another commissioner for a major in the same OR' do
          [c1, c2].each { |company| win_auction(company) }
          float_minor!(ju, player, hex_id: 'C4')
          act(Action::Pass) until game.current_entity == player
          float_major!(ms)
          advance_to_track(ju)
          lay_tile(ju, 'L52', 'C4', 5)
          lay_tile(c1, 'L50', 'D5', 2)
          act(Action::BuyTrain, train: depot_train('2n'), price: 80)
          or_round = game.round
          advance_to_track(ms)
          player_cash = player.cash
          expect(game.round).to be(or_round)

          lay_tile(c2, '57', 'B9', 1)

          expect(player.cash).to eq(player_cash + 35)
          expect(game.round.active_step.actions(ms)).to include('lay_tile')
        end
      end
    end
  end
end
