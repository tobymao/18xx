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

      context 'with a P5 station' do
        let(:ncr) { game.corporation_by_id('NCR') }

        def place_displaced(city)
          tokener = game.round.pending_tokens.first[:token].corporation
          game.process_action(Engine::Action::PlaceToken.new(nwr, city: city, tokener: tokener)).maybe_raise!
        end

        def corporations_by_city
          delhi.tile.cities.map { |c| c.tokens.compact.map(&:corporation) }
        end

        def place_p5_station
          delhi.tile.cities.last.place_token(ncr, ncr.find_token_by_type, free: true, cheater: 1)
        end

        it 'still places the home token of SPD on the white tile' do
          place_p5_station
          game.place_home_token(spd)

          expect(corporations_by_city).to contain_exactly([nwr], [ncr, spd])
        end

        it 'places both displaced tokens while SPD has not floated' do
          place_p5_station
          lay_yellow_oo(nwr)
          expect(delhi.tile.cities.map(&:slots)).to eq([1, 1])

          place_displaced(delhi.tile.cities.last)
          game.process_action(step.auto_actions(nwr).first).maybe_raise!

          expect(corporations_by_city).to eq([[ncr], [nwr]])
          expect(game.round.pending_tokens).to be_empty
        end

        it 'keeps SPD out of the city of NWR when it floats on the yellow tile' do
          place_p5_station
          lay_yellow_oo(nwr)
          place_displaced(delhi.tile.cities.last)
          game.process_action(step.auto_actions(nwr).first).maybe_raise!
          game.place_home_token(spd)

          expect(step.available_city?(spd, delhi.tile.cities.last)).to be(false)
          expect(step.auto_actions(spd).map(&:city)).to eq([delhi.tile.cities.first])
          game.process_action(step.auto_actions(spd).first).maybe_raise!

          expect(corporations_by_city).to eq([[ncr, spd], [nwr]])
        end

        it 'lets the tile layer choose either full city for a displaced P5 station' do
          game.place_home_token(spd)
          place_p5_station
          lay_yellow_oo(nwr)
          expect(delhi.tile.cities.map(&:slots)).to eq([1, 1])

          place_displaced(delhi.tile.cities.first)
          place_displaced(delhi.tile.cities.last)

          expect(step.auto_actions(nwr)).to be_nil
          delhi.tile.cities.each { |c| expect(step.can_replace_token?(nwr, c.tokens.first)).to be(true) }
          place_displaced(delhi.tile.cities.first)

          expect(corporations_by_city).to eq([[nwr, ncr], [spd]])
          expect(game.round.pending_tokens).to be_empty
        end

        it 'keeps SPD out of the city of NWR after a P5 station there is removed' do
          lay_yellow_oo(nwr)
          place_displaced(delhi.tile.cities.first)
          delhi.tile.cities.first.place_token(ncr, ncr.find_token_by_type, free: true, cheater: true)
          ncr.placed_tokens.each(&:remove!)
          expect(delhi.tile.cities.map(&:tokens)).to match([[have_attributes(corporation: nwr), nil], [nil]])

          game.place_home_token(spd)

          expect(step.auto_actions(spd).map(&:city)).to eq([delhi.tile.cities.last])
          game.process_action(step.auto_actions(spd).first).maybe_raise!
          expect(corporations_by_city).to eq([[nwr], [spd]])
        end

        it 'gives GIPR the home station of NWR when it closes' do
          place_p5_station
          allow(game.gipr).to receive(:floated?).and_return(true)

          expect { game.close_corporation(nwr) }.to change(game, :gipr_exchange_tokens).by(-1)

          expect(corporations_by_city).to eq([[game.gipr], [ncr]])
        end

        it 'lets GIPR exchange another station of a closing corporation' do
          place_p5_station
          token = delhi.tile.cities.last.tokens.first
          exchange_token = Engine::Token.new(game.gipr, type: :exchange)
          game.round.pending_exchange_tokens << {
            entity: game.gipr,
            hexes: [delhi],
            token: token,
            exchange_token: exchange_token,
          }
          exchange_step = game.round.steps.find { |s| s.is_a?(Engine::Game::G18India::Step::ExchangeToken) }

          exchange_step.process_remove_token(Engine::Action::RemoveToken.new(game.gipr, city: token.city, slot: 0))

          expect(corporations_by_city).to eq([[nwr], [game.gipr]])
        end

        [true, false].each do |home_placed|
          it "lets GIPR place its own displaced #{home_placed ? 'P5 station' : 'home token'} after laying the tile" do
            gipr = game.gipr
            gipr.tokens.first.used = home_placed
            token = home_placed ? gipr.tokens[1] : gipr.tokens.first
            delhi.tile.cities.last.place_token(gipr, token, free: true, cheater: true)
            allow(game).to receive(:token_owner).and_return(gipr)
            lay_yellow_oo(nwr)

            until game.round.pending_tokens.empty?
              expect(step.actions(gipr)).to eq(%w[place_token])
              action = step.auto_actions(gipr)&.first ||
                Engine::Action::PlaceToken.new(gipr, city: delhi.tile.cities.last, tokener: step.token.corporation)
              game.process_action(action).maybe_raise!
            end

            expect(corporations_by_city).to eq([[gipr], [nwr]])
          end
        end
      end
    end

    context 'when neither Delhi corporation has floated' do
      let(:game) { fixture_at_action(10, clear_cache: true) }

      it 'does not offer reserved Delhi to GIPR as a home' do
        expect(delhi.tile.token_blocked_by_reservation?(game.gipr)).to be(true)
        expect(game.home_token_locations(game.gipr)).not_to include(delhi)
      end
    end
  end

  describe 'Nationalization-Exchange-Token' do
    let(:game) { fixture_at_action(45, clear_cache: true) }

    it 'keeps the token step open for the owner of P5 when no normal token can be placed' do
      p5 = game.company_by_id('P5')

      expect(p5.owner).to eq(game.current_entity.owner)
      expect(game.token_graph_for_entity(game.current_entity).can_token?(game.current_entity)).to be_falsey
      expect(game.round.active_step).to be_a(Engine::Game::G18India::Step::Token)
      expect(game.round.actions_for(p5)).to include('place_token')
    end
  end

  describe 'TR-Nepal-Home-Token' do
    let(:game) { fixture_at_action(123, clear_cache: true) }
    let(:nepal) { game.hex_by_id('M10').tile }
    let(:p5) { game.company_by_id('P5') }
    let(:eir) { game.corporation_by_id('EIR') }
    let(:ncr) { game.corporation_by_id('NCR') }
    let(:nwr) { game.corporation_by_id('NWR') }
    let(:tr) { game.corporation_by_id('TR') }
    let(:step) { game.round.steps.find { |s| s.is_a?(Engine::Game::G18India::Step::HomeTrack) } }

    def corporations_by_city
      nepal.cities.map { |city| city.tokens.compact.map(&:corporation) }
    end

    def place_p5_station(city)
      game.process_action(Engine::Action::PlaceToken.new(p5, city: city, slot: 0, tokener: eir)).maybe_raise!
    end

    it 'lets TR place its home token when P5 took the last city in Nepal' do
      place_p5_station(nepal.cities.first)
      game.place_home_token(tr)

      expect(step.auto_actions(tr)).to be_nil
      nepal.cities.each { |city| expect(step.can_replace_token?(tr, city.tokens.first)).to be(true) }
      game.process_action(Engine::Action::PlaceToken.new(tr, city: nepal.cities.first, slot: 0)).maybe_raise!

      expect(corporations_by_city).to eq([[eir, tr], [ncr]])
      expect(game.round.pending_tokens).to be_empty
    end

    it 'places TR in the only open city in Nepal' do
      place_p5_station(nepal.cities.last)
      game.place_home_token(tr)
      game.process_action(step.auto_actions(tr).first).maybe_raise!

      expect(corporations_by_city).to eq([[tr], [ncr, eir]])
    end

    it 'keeps Nepal reserved for TR when the P5 station is removed' do
      place_p5_station(nepal.cities.first)
      nepal.cities.first.tokens.first.remove!

      nepal.cities.each { |city| expect(city.tokenable?(nwr, free: true)).to be(false) }
    end

    it 'does not offer P5 during the track step' do
      game = fixture_at_action(122, clear_cache: true)

      expect(game.round.active_step).to be_a(Engine::Game::G18India::Step::Track)
      expect(game.round.actions_for(game.company_by_id('P5'))).to be_empty
    end

    it 'offers no home tiles for GIPR in Nepal' do
      expect(step.potential_tiles(game.gipr, nepal.hex)).to eq([])
    end
  end

  context 'with BR in the game' do
    let(:game) { described_class.new(%w[a b c], seed: 1) }
    let(:mumbai) { game.hex_by_id('D23').tile }
    let(:br) { game.corporation_by_id('BR') }

    it 'lets BR use either city in Mumbai when both are full' do
      others = game.corporations.reject { |corporation| [br, game.gipr].include?(corporation) }
      mumbai.cities.flat_map { |city| [city] * city.slots }.zip(others).each do |city, corporation|
        city.place_token(corporation, corporation.find_token_by_type, free: true, cheater: 1)
      end
      expect(mumbai.reservations).to eq([br])
      expect(game.home_hex_cities_for(br, mumbai.hex)).to eq(mumbai.cities)

      game.place_token_on_home_hex!(br.find_token_by_type, mumbai.cities.last)

      expect(mumbai.cities.last.tokened_by?(br)).to be(true)
      expect(mumbai.reservations).to be_empty
    end
  end
end
