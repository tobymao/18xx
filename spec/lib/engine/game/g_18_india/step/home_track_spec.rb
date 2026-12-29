# frozen_string_literal: true

require 'spec_helper'

# fixture_at_action derives the game title from the outermost describe class (.title),
# so this spec must be rooted at the Game class rather than the Step class.
describe Engine::Game::G18India::Game do
  describe 'OO-Fix' do
    describe Engine::Game::G18India::Step::HomeTrack do
      # See HomeTrack#any_open_cities? for the GH #11461 bug this covers.
      let(:game) { fixture_at_action(37, clear_cache: true) }
      let(:kgf) { game.corporation_by_id('KGF') }
      let(:home_hex) { game.hex_by_id(kgf.coordinates) }
      let(:step) { described_class.new(game, game.round) }

      before do
        game.round.pending_tokens << { entity: kgf, hexes: [home_hex], token: kgf.find_token_by_type }
        game.round.clear_cache!
      end

      def stub_empty_board
        allow(game).to receive(:open_city_hexes).and_return([])
        allow(game).to receive(:town_to_green_city_hexes).and_return([])
      end

      describe '#actions' do
        it 'offers place_token for a fixed-home corp even when no other city/town is open' do
          stub_empty_board

          expect(step.actions(kgf)).to eq(%w[place_token])
        end

        it 'still offers place_token for a fixed-home corp when the board has open cities' do
          expect(step.actions(kgf)).to eq(%w[place_token])
        end

        it 'returns [] for an entity that is not the pending entity' do
          other = game.corporations.find { |c| c != kgf }
          expect(step.actions(other)).to eq([])
        end

        it "still gates GIPR's flexible placement on board-wide availability" do
          gipr = game.gipr
          game.round.pending_tokens.clear
          game.round.pending_tokens << { entity: gipr, hexes: [], token: gipr.find_token_by_type }
          game.round.clear_cache!
          stub_empty_board

          expect(step.actions(gipr)).to eq([])
        end
      end

      describe '#process_place_token' do
        it "places the corporation's token on its home hex and clears the pending queue" do
          stub_empty_board
          city = home_hex.tile.cities.first
          action = Engine::Action::PlaceToken.new(kgf, city: city)

          step.process_place_token(action)

          expect(city.tokened_by?(kgf)).to eq(true)
          expect(game.round.pending_tokens).to eq([])
        end
      end
    end
  end

  describe 'OO-Second-Corp-After-Yellow' do
    let(:nwr) { game.corporation_by_id('NWR') }
    let(:spd) { game.corporation_by_id('SPD') }
    let(:delhi) { game.hex_by_id('G8') }
    let(:step) { game.round.active_step }

    def lay_yellow_oo(entity)
      tile = game.tiles.find { |t| t.name == '235' }
      game.process_action(Engine::Action::LayTile.new(entity, tile: tile, hex: delhi, rotation: 0)).maybe_raise!
    end

    context 'when SPD floats after NWR laid yellow Delhi' do
      let(:game) { fixture_at_action(173, clear_cache: true) }

      it 'has SPD pending on the yellow Delhi tile with one open city' do
        expect(step).to be_a(Engine::Game::G18India::Step::HomeTrack)
        expect(step.pending_entity).to eq(spd)
        expect(step.actions(spd)).to eq(%w[place_token])
        expect(delhi.tile.cities.count { |c| !c.tokened? }).to eq(1)
      end

      it 'auto-places SPD in the last open city through auto_actions' do
        actions = step.auto_actions(spd)

        expect(actions.size).to eq(1)
        game.process_action(actions.first).maybe_raise!

        names = delhi.tile.cities.flat_map { |c| c.tokens.compact.map { |t| t.corporation.name } }
        expect(names).to contain_exactly('NWR', 'SPD')
        expect(game.round.pending_tokens).to eq([])
      end

      it 'places SPD in the open city when chosen manually' do
        city = delhi.tile.cities.reject(&:tokened?).first
        game.process_action(Engine::Action::PlaceToken.new(spd, city: city)).maybe_raise!

        expect(city.tokened_by?(spd)).to eq(true)
        expect(game.round.pending_tokens).to eq([])
      end

      it 'does not queue a home token already pending as a displaced token' do
        game.round.pending_tokens.clear
        game.round.pending_tokens << { entity: nwr, hexes: [delhi], token: spd.find_token_by_type }

        game.place_home_token(spd)

        expect(game.round.pending_tokens.size).to eq(1)
      end
    end

    context 'when Delhi is still white' do
      let(:game) { fixture_at_action(52, clear_cache: true) }

      it 'refreshes the graph after placing on the white tile' do
        graph = game.graph_for_entity(spd)
        expect(graph.connected_hexes(spd)).to be_empty

        game.place_home_token(spd)

        expect(delhi.tile.paths).to be_empty
        expect(graph.connected_hexes(spd)).to include(delhi)
      end

      it 'has the operating corporation place the token displaced by a player-owned private' do
        p2 = game.company_by_id('P2')
        p2.owner = nwr.player
        nwr.player.companies << p2
        lay_yellow_oo(p2)

        expect(step.current_entity).to eq(nwr)

        city = delhi.tile.cities.last
        action = Engine::Action::PlaceToken.new(nwr, city: city, tokener: game.token_owner(step.current_entity))
        game.process_action(action).maybe_raise!

        expect(city.tokened_by?(nwr)).to eq(true)
        expect(game.round.pending_tokens).to be_empty
      end

      context 'with both home tokens placed' do
        before { game.place_home_token(spd) }

        it 'queues one pending token per displaced token, both placed by the tile layer' do
          lay_yellow_oo(nwr)

          pending = game.round.pending_tokens
          expect(pending.map { |p| p[:entity] }).to eq([nwr, nwr])
          expect(pending.map { |p| p[:token].corporation.name }).to contain_exactly('NWR', 'SPD')
          expect(delhi.tile.cities.flat_map(&:tokens).compact).to be_empty
        end

        it 'auto-places the second displaced token once the first is placed' do
          lay_yellow_oo(nwr)
          tokener = game.round.pending_tokens.first[:token].corporation
          game.process_action(Engine::Action::PlaceToken.new(nwr, city: delhi.tile.cities.first, tokener: tokener)).maybe_raise!

          actions = game.round.active_step.auto_actions(nwr)
          expect(actions.size).to eq(1)
          game.process_action(actions.first).maybe_raise!

          expect(delhi.tile.cities.map { |c| c.tokens.compact.size }).to eq([1, 1])
          expect(game.round.pending_tokens).to eq([])
        end
      end
    end
  end
end
