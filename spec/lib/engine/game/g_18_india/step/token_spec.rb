# frozen_string_literal: true

require 'spec_helper'

# fixture_at_action derives the game title from the outermost describe class (.title),
# so this spec must be rooted at the Game class rather than the Step class.
describe Engine::Game::G18India::Game do
  describe 'OO-Fix' do
    describe Engine::Game::G18India::Step::Token do
      let(:game) { fixture_at_action(146, clear_cache: true) }
      let(:wr) { game.corporation_by_id('WR') }
      let(:step) { game.round.active_step }

      def give_to_president(sym)
        company = game.company_by_id(sym)
        company.owner = wr.owner
        wr.owner.companies << company
      end

      def lay_tile(entity, hex_id, tile_id, rotation)
        game.process_action(Engine::Action::LayTile.new(entity,
                                                        hex: game.hex_by_id(hex_id),
                                                        tile: game.tile_by_id(tile_id),
                                                        rotation: rotation))
      end

      def use_track_action
        lay_tile(wr, 'G8', '68-0', 2)
      end

      it 'is skipped when no station is in reach and the president has no track private' do
        use_track_action

        expect(step).to be_a(Engine::Game::G18India::Step::Route)
      end

      {
        'P2' => ['Portuguese EIC', 'D19', '4-1', 0, 'D23'],
        'P3' => ['Dutch EIC', 'F11', '205-0', 1, 'F11'],
      }.each do |sym, (name, hex_id, tile_id, rotation, station_hex_id)|
        describe "when the president holds #{sym}" do
          before do
            give_to_president(sym)
            use_track_action
          end

          it 'waits with only pass' do
            expect(step).to be_a(described_class)
            expect(step.actions(wr)).to eq(%w[pass])
            expect(step.help).to eq("No station can be placed yet. #{name} may lay track first.")
          end

          it "lets WR place a station that #{sym} brings into reach" do
            lay_tile(game.company_by_id(sym), hex_id, tile_id, rotation)
            expect(step.actions(wr)).to eq(%w[place_token pass])
            expect(step.help).to eq('')

            city = game.hex_by_id(station_hex_id).tile.cities.first
            game.process_action(Engine::Action::PlaceToken.new(wr, city: city, slot: city.get_slot(wr)))

            expect(city.tokened_by?(wr)).to be(true)
            expect(game.round.active_step).to be_a(Engine::Game::G18India::Step::Route)
          end
        end
      end

      describe 'when the president holds a track private' do
        before do
          give_to_president('P2')
          use_track_action
        end

        it 'moves on when the president passes' do
          game.process_action(Engine::Action::Pass.new(wr))

          expect(game.round.active_step).to be_a(Engine::Game::G18India::Step::Route)
        end

        it 'does not wait when WR cannot pay for a station' do
          wr.spend(wr.cash, game.bank)

          expect(step.actions(wr)).to eq([])
        end

        it 'does not wait when WR has no stations left' do
          wr.tokens.select!(&:used)

          expect(step.actions(wr)).to eq([])
        end
      end
    end
  end
end
