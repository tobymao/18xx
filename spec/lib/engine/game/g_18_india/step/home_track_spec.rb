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

  # NWR already laid yellow OO Delhi; SPD then launches with its home token pending (GH #13620).
  describe 'OO-Second-Corp-After-Yellow' do
    describe Engine::Game::G18India::Step::HomeTrack do
      let(:game) { fixture_at_action(173, clear_cache: true) }
      let(:spd) { game.corporation_by_id('SPD') }
      let(:delhi) { game.hex_by_id('G8') }
      let(:step) { game.round.active_step }

      it 'has SPD pending on the yellow Delhi tile with one open city' do
        expect(step).to be_a(described_class)
        expect(step.pending_entity).to eq(spd)
        expect(step.actions(spd)).to eq(%w[place_token])
        expect(delhi.tile.cities.count { |c| !c.tokened? }).to eq(1)
      end

      it 'auto-places SPD in the last open city through auto_actions' do
        actions = step.auto_actions(spd)

        expect(actions.size).to eq(1)
        game.process_action(actions.first)

        expect(game.exception).to be_nil
        names = delhi.tile.cities.flat_map { |c| c.tokens.compact.map { |t| t.corporation.name } }
        expect(names).to contain_exactly('NWR', 'SPD')
        expect(game.round.pending_tokens).to eq([])
      end

      it 'places SPD in the open city when chosen manually' do
        city = delhi.tile.cities.reject(&:tokened?).first
        game.process_action(Engine::Action::PlaceToken.new(spd, city: city))

        expect(game.exception).to be_nil
        expect(city.tokened_by?(spd)).to eq(true)
        expect(game.round.pending_tokens).to eq([])
      end

      describe '#oo_corporation?' do
        it 'is false for a player or nil, true for an OO corporation' do
          expect(game.oo_corporation?(game.players.first)).to be_falsey
          expect(game.oo_corporation?(nil)).to be_falsey
          expect(game.oo_corporation?(spd)).to eq(true)
          expect(game.oo_corporation?(game.gipr)).to eq(false)
        end
      end

      describe '#pending_token' do
        it 'does not raise when a displaced OO token is queued under a player' do
          token = spd.find_token_by_type
          game.round.pending_tokens.clear
          game.round.pending_tokens << { entity: game.players.first, hexes: [delhi], token: token }

          expect(step.pending_token[:token]).to eq(token)
        end
      end

      describe 'Game#place_oo_home_token' do
        it 'does not queue a home token already pending as a displaced token' do
          nwr = game.corporation_by_id('NWR')
          token = spd.find_token_by_type
          game.round.pending_tokens.clear
          game.round.pending_tokens << { entity: nwr, hexes: [delhi], token: token }

          game.place_oo_home_token(spd)

          expect(game.round.pending_tokens.size).to eq(1)
        end
      end
    end
  end

  # NWR is about to lay yellow OO Delhi. SPD's token is put on the white tile too, so that
  # laying the tile displaces both tokens.
  describe 'OO-Second-Corp-After-Yellow' do
    describe Engine::Game::G18India::Step::Track do
      let(:game) { fixture_at_action(52, clear_cache: true) }
      let(:nwr) { game.corporation_by_id('NWR') }
      let(:spd) { game.corporation_by_id('SPD') }
      let(:delhi) { game.hex_by_id('G8') }

      before do
        city = delhi.tile.cities.reject(&:tokened?).first
        city.place_token(spd, spd.find_token_by_type, free: true)
      end

      def lay_yellow_oo
        tile = game.tiles.find { |t| t.name == '235' }
        game.process_action(Engine::Action::LayTile.new(nwr, tile: tile, hex: delhi, rotation: 0))
      end

      it 'queues one pending token per displaced token, both placed by the tile layer' do
        lay_yellow_oo

        expect(game.exception).to be_nil
        pending = game.round.pending_tokens
        expect(pending.map { |p| p[:entity] }).to eq([nwr, nwr])
        expect(pending.map { |p| p[:token].corporation.name }).to contain_exactly('NWR', 'SPD')
        expect(delhi.tile.cities.flat_map(&:tokens).compact).to be_empty
      end

      it 'auto-places the second displaced token once the first is placed' do
        lay_yellow_oo
        first_city = delhi.tile.cities.first
        tokener = game.round.pending_tokens.first[:token].corporation
        game.process_action(Engine::Action::PlaceToken.new(nwr, city: first_city, tokener: tokener))

        step = game.round.active_step
        actions = step.auto_actions(nwr)
        expect(actions.size).to eq(1)
        game.process_action(actions.first)

        expect(game.exception).to be_nil
        expect(delhi.tile.cities.map { |c| c.tokens.compact.size }).to eq([1, 1])
        expect(game.round.pending_tokens).to eq([])
      end
    end
  end
end
