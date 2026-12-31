# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G1822PNW::Game do
  def fixture_data(name)
    JSON.parse(File.read(File.join(FIXTURES_DIR, '1822PNW', "#{name}.json")))
  end

  def action_from_fixture(name, id)
    fixture_data(name)['actions'].find { |a| a['id'] == id }
  end

  def fixture_game(name, at_action)
    Engine::Game.load(fixture_data(name), at_action: at_action, strict: true).maybe_raise!
  end

  def lay_tile_action(game, entity_id, hex_id, tile_name, rotation = 0)
    entity = game.company_by_id(entity_id) || game.corporation_by_id(entity_id)
    tile = game.tiles.find { |t| t.name == tile_name && t.hex.nil? } ||
           game.tiles.find { |t| t.name == tile_name }
    Engine::Action::LayTile.new(entity, hex: game.hex_by_id(hex_id), tile: tile, rotation: rotation)
  end

  describe 'P18 Boom Town' do
    it 'uses the normal upgrade action and cannot follow a normal lay' do
      normal = action_from_fixture('mill_ski_coal', 362)

      game = fixture_game('mill_ski_coal', 361)
      game.process_action(normal).maybe_raise!
      p18 = game.company_by_id('P18')
      expect(game.round.active_step(p18).available_hex(p18, game.hex_by_id('A10'))).to be_falsey
      expect do
        game.process_action(lay_tile_action(game, 'P18', 'A10', 'PNW3')).maybe_raise!
      end.to raise_error(Engine::GameError)

      game = fixture_game('mill_ski_coal', 361)
      game.process_action(lay_tile_action(game, 'P18', 'A10', 'PNW3')).maybe_raise!
      expect(game.company_by_id('P18').closed?).to eq(true)
      expect(game.round.num_laid_track).to eq(1)
      expect(game.round.upgraded_track).to eq(true)
      expect do
        game.process_action(normal).maybe_raise!
      end.to raise_error(Engine::GameError)
    end

    it 'works with P11 in either order without P11 using the normal build' do
      game = fixture_game('mill_ski_coal', 361)
      game.process_action(lay_tile_action(game, 'P18', 'A10', 'PNW3')).maybe_raise!
      game.process_action(lay_tile_action(game, 'P11', 'B11', '7', 1)).maybe_raise!

      game = fixture_game('mill_ski_coal', 361)
      game.process_action(lay_tile_action(game, 'P11', 'B17', '7', 3)).maybe_raise!
      game.process_action(lay_tile_action(game, 'P11', 'C20', '8', 0)).maybe_raise!
      expect(game.round.num_laid_track).to eq(0)
      expect(game.round.upgraded_track).to eq(false)
      game.process_action(lay_tile_action(game, 'P18', 'A10', 'PNW3')).maybe_raise!

      game = fixture_game('269276', 1037)
      p18 = game.company_by_id('P18')
      game.process_action(lay_tile_action(game, 'P11', 'G8', '141', 0)).maybe_raise!
      expect(game.round.num_laid_track).to eq(0)
      game.process_action(lay_tile_action(game, 'P18', 'A10', 'PNW3')).maybe_raise!
      expect(p18.closed?).to eq(true)

      game = fixture_game('269276', 1037)
      game.process_action(lay_tile_action(game, 'P18', 'A10', 'PNW3')).maybe_raise!
      game.process_action(lay_tile_action(game, 'P11', 'G8', '141', 0)).maybe_raise!
    end
  end

  describe 'P19 Rockport Coal Mine' do
    it 'replaces the normal build actions and cannot follow a normal lay' do
      normal = action_from_fixture('mill_ski_coal', 362)

      game = fixture_game('mill_ski_coal', 361)
      game.process_action(normal).maybe_raise!
      p19 = game.company_by_id('P19')
      expect(game.round.active_step(p19).available_hex(p19, game.hex_by_id('H17'))).to be_falsey
      expect do
        game.process_action(lay_tile_action(game, 'P19', 'H17', 'PNW4')).maybe_raise!
      end.to raise_error(Engine::GameError)

      game = fixture_game('mill_ski_coal', 361)
      game.process_action(lay_tile_action(game, 'P19', 'H17', 'PNW4')).maybe_raise!
      expect do
        game.process_action(normal).maybe_raise!
      end.to raise_error(Engine::GameError)
    end

    it 'leaves a major no yellow lay after placing the mine on a white mountain hex' do
      game = fixture_game('no_tokens_left', 663)
      expect(game.current_entity.type).to eq(:major)
      expect(game.hex_by_id('M14').tile.color).to eq(:white)

      game.process_action(lay_tile_action(game, 'P19', 'M14', 'PNW4')).maybe_raise!

      expect(game).to have_available_hexes([])
      expect do
        game.process_action(lay_tile_action(game, 'NP', 'I14', '8', 1)).maybe_raise!
      end.to raise_error(Engine::GameError, 'Cannot lay a yellow now')
    end

    it 'works with P11 in either order without P11 using the normal build' do
      game = fixture_game('mill_ski_coal', 361)
      game.process_action(lay_tile_action(game, 'P19', 'H17', 'PNW4')).maybe_raise!
      game.process_action(lay_tile_action(game, 'P11', 'B17', '7', 3)).maybe_raise!

      game = fixture_game('mill_ski_coal', 361)
      game.process_action(lay_tile_action(game, 'P11', 'B17', '7', 3)).maybe_raise!
      game.process_action(lay_tile_action(game, 'P11', 'C20', '8', 0)).maybe_raise!
      expect(game.round.num_laid_track).to eq(0)
      game.process_action(lay_tile_action(game, 'P19', 'H17', 'PNW4')).maybe_raise!
      expect(game.round.num_laid_track).to eq(2)
    end
  end

  describe '269276' do
    it 'does not include associated minors for majors that were started '\
       'directly as valid choices for P20' do
      game = fixture_at_action(976)

      actual = game.active_step.p20_targets
      expected = [game.corporation_by_id('17'), game.corporation_by_id('20')]

      expect(actual).to eq(expected)
    end
  end

  describe '165580' do
    it 'does not highlight regular hexes after the normal tile lays are used while P12 is unused' do
      game = fixture_at_action(595)

      expect(game).to have_available_hexes([])
    end

    it 'only highlights hexes where P12 can lay a port tile' do
      game = fixture_at_action(595)
      p12 = game.company_by_id('P12')
      special_track = game.round.active_step(p12)

      hexes = game.hexes.select { |hex| special_track.available_hex(p12, hex) }.map(&:id)

      expect(hexes).to contain_exactly('B7', 'D9', 'E8', 'I10')
    end
  end

  describe '1822PNW_game_end_stock_market' do
    it ':stock market ending takes precedence, even when triggered after :bank ending was triggered' do
      game = fixture_at_action(1372)

      expect(game.finished).to eq(false)
      expect(game.bank.broken?).to eq(false)
      expect(game.stock_market.max_reached?).to be_nil
      expect(game.game_ending_description).to be_nil

      game.process_to_action(1373)
      expect(game.finished).to eq(false)
      expect(game.bank.broken?).to eq(true)
      expect(game.stock_market.max_reached?).to be_nil
      expect(game.game_ending_description).to eq('Bank Broken : Game Ends at conclusion of OR 9.2')

      game.process_to_action(1398)
      expect(game.finished).to eq(false)
      expect(game.bank.broken?).to eq(true)
      expect(game.stock_market.max_reached?).to eq(true)
      expect(game.game_ending_description).to eq('Company hit max stock value : Game Ends at conclusion of this OR (9.2)')

      game.process_to_action(1426)
      expect(game.finished).to eq(true)
      expect(game.bank.broken?).to eq(true)
      expect(game.stock_market.max_reached?).to eq(true)
      expect(game.game_ending_description).to eq('Company hit max stock value')
      expect(game.round.round_num).to eq(2)
    end
  end

  describe 'merger_high_value_minors' do
    it 'can only par at $100' do
      game = fixture_at_action(156)

      m6 = game.corporation_by_id('6')
      m18 = game.corporation_by_id('18')

      expect(game.player_value(m6.owner)).to eq(1920)
      expect(game.active_step.valid_par_prices(m6, m18)).to eq([100])
    end

    it 'merging 6 and 18 will give the president 6 shares and all their cash' do
      game = fixture_at_action(158)

      m6 = game.corporation_by_id('6')
      m18 = game.corporation_by_id('18')
      ornc = game.corporation_by_id('ORNC')

      expect(game.player_value(m6.owner)).to eq(1920)
      expect(game.active_step.choice_name).to eq('Choose number of shares to make up minors value of $670')
      expect(game.active_step.choices).to eq({ '6' => 'Player 1 receives 6 shares and $31' })
      expect(m6.cash).to eq(0)
      expect(m18.cash).to eq(0)
      expect(ornc.cash).to eq(31)
    end

    it 'president lost value after merge, the major has no cash left' do
      game = fixture_at_action(160)

      m6 = game.corporation_by_id('6')
      m18 = game.corporation_by_id('18')
      ornc = game.corporation_by_id('ORNC')

      expect(m6.closed?).to eq(true)
      expect(m18.closed?).to eq(true)
      expect(game.player_value(ornc.owner)).to eq(1881)
      expect(ornc.cash).to eq(0)
    end
  end

  describe 'rockport_token' do
    it "does not provide connectivity when cut off from the owning Major's network" do
      game = fixture_at_action(989)

      gnr = game.corporation_by_id('GNR')
      rockport = game.company_by_id('P19')
      coal_hex = game.coal_token.hex

      expect(coal_hex.id).to eq('F17')
      expect(rockport.owner).to eq(gnr)
      expect(game.current_entity).to eq(gnr)
      expect(game.active_step).to be_a(Engine::Game::G1822PNW::Step::Track)

      expect(game).to have_available_hexes(%w[A22 B23 C22 C24 D19 D21 D23 E22 F21 F23])
    end

    it 'does not block the owning Major' do
      game = fixture_at_action(1091)

      gnr = game.corporation_by_id('GNR')
      rockport = game.company_by_id('P19')
      coal_hex = game.coal_token.hex

      expect(coal_hex.id).to eq('F17')
      expect(rockport.owner).to eq(gnr)
      expect(game.current_entity).to eq(gnr)
      expect(game.active_step).to be_a(Engine::Game::G1822PNW::Step::Track)

      expect(game).to have_available_hexes(%w[A10 A12 A14 A16 A22 A8 B17 B23 B7 B9 C10 C12
                                              C18 C22 C24 D11 D13 D19 D21 D23 E10 E2 E20 E22
                                              E8 F1 F15 F17 F19 F21 F23 F3 F5 F7 F9 G12 G14
                                              G16 G18 G2 G20 G22 G4 G6 G8 H11 H13 H19 H7 H9
                                              I10 I12 I14 I16 I8 J11 J13 J15 J7 J9 K10 K12
                                              K6 L13 L19 L3 L5 M12 M14 M18 M2 M4 M6 N15 N19
                                              N5 N7 N9 O10 O12 O14 O16 O18 O20 O4 O6 O8 P11
                                              P13 P15 P17 P19 P5 P7 P9])
    end

    it 'does not count as a token for E-train' do
      game = fixture_at_action(1092)

      gnr = game.corporation_by_id('GNR')
      rockport = game.company_by_id('P19')
      coal_hex = game.coal_token.hex

      expect(gnr.tokens[1].hex.id).to eq('F23')
      expect(coal_hex.id).to eq('F17')
      expect(rockport.owner).to eq(gnr)
      expect(game.current_entity).to eq(gnr)
      expect(game.active_step).to be_a(Engine::Game::G1822::Step::Route)

      action = Engine::Action::RunRoutes.action_from_h(
        {
          'type' => 'run_routes',
          'entity' => 'GNR',
          'entity_type' => 'corporation',
          'routes' => [{
            'train' => '7-2',
            'connections' => [%w[F17 F19 F21 F23]],
            'hexes' => %w[F23 F17],
            'revenue' => 160,
            'revenue_str' => 'F23-F17',
            'nodes' => %w[F17-0 F23-0],
          }],
        },
        game
      )
      route = action.routes.first

      expect do
        game.check_distance(route, route.stops)
      end.to raise_error(Engine::GameError, 'E-train route must have at least 2 tokened cities')
    end
  end

  describe 'no_tokens_left' do
    it 'P11 counts a token city lay as its tile upgrade' do
      game = fixture_at_action(510, clear_cache: true)

      p11 = game.company_by_id('P11')
      portland = game.hex_by_id('O8')
      special_track = game.round.steps.find { |step| step.is_a?(Engine::Game::G1822PNW::Step::SpecialTrack) }

      allow(special_track).to receive(:lay_tile)

      expect(game.abilities(p11).upgrade_count).to eq(1)

      special_track.process_lay_tile(
        Engine::Action::LayTile.new(p11, hex: portland, tile: game.tile_by_id('X25-0'), rotation: 0)
      )

      expect(p11.closed?).to be(true)
    end

    it 'P11 is closed after laying a yellow tile in a token city' do
      game = fixture_at_action(510, clear_cache: true)

      p11 = game.company_by_id('P11')
      portland = game.hex_by_id('O8')
      special_track = game.round.steps.find { |step| step.is_a?(Engine::Game::G1822PNW::Step::SpecialTrack) }

      allow(special_track).to receive(:lay_tile)

      special_track.process_lay_tile(
        Engine::Action::LayTile.new(p11, hex: portland, tile: game.tile_by_id('X24-0'), rotation: 0)
      )

      expect(p11.closed?).to be(true)
    end
  end

  describe 'mill_ski_coal' do
    it 'does not allow mill or ski companies to use the coal hex' do
      # https://boardgamegeek.com/thread/3533826/article/46291488#46291488
      game = fixture_at_action(592)

      mill = game.company_by_id('P15')
      ski = game.company_by_id('P17')
      coal_hex = game.hex_by_id('J17')

      # coal tile is on the hex
      expect(coal_hex.tile.name).to eq('PNW4')

      assign_step = game.round.step_for(mill, 'assign')
      expect(assign_step.available_hex_mill?(mill, coal_hex)).to eq(false)
      expect(assign_step.available_hex_ski(ski, coal_hex)).to eq(false)
    end
  end

  describe 'p19_merge_coal_company_4' do
    context '17 closes' do
      it 'its home is not reserved by SPS' do
        game = fixture_at_action(61)

        m17 = game.corporation_by_id('17')
        sps = game.corporation_by_id('SPS')
        portland = game.hex_by_id('O8').tile.cities[0]

        expect(sps.tokens.count(&:used)).to eq(0)
        expect(portland.available_slots).to eq(2)
        expect(portland.reserved_by?(m17)).to eq(true)
        expect(portland.reserved_by?(sps)).to eq(false)
        expect(m17.closed?).to eq(false)

        game.process_to_action(62)

        expect(sps.tokens.count(&:used)).to eq(0)
        expect(portland.available_slots).to eq(3)
        expect(portland.reserved_by?(m17)).to eq(false)
        expect(portland.reserved_by?(sps)).to eq(false)
        expect(m17.closed?).to eq(true)
      end
    end
  end

  describe '273208' do
    context 'SPS starts' do
      it 'when SPS starts with a full home city, its token goes into an extra slot' do
        game = fixture_at_action(1146, clear_cache: true)

        gnr = game.corporation_by_id('GNR')
        sps = game.corporation_by_id('SPS')
        portland = game.hex_by_id('O8').tile.cities[0]
        other = game.corporation_by_id('17')

        portland.place_token(other, Engine::Token.new(other), free: true, check_tokenable: false)
        expect(game.current_entity).to eq(gnr)
        expect(portland.available_slots).to eq(0)
        expect(portland.slots(all: true)).to eq(4)
        expect(portland.tokened_by?(sps)).to eq(false)

        game.process_to_action(1147)

        expect(game.current_entity).to eq(sps)
        expect(portland.available_slots).to eq(0)
        expect(portland.slots(all: true)).to eq(5)
        expect(portland.tokened_by?(sps)).to eq(true)
      end
    end

    context 'Paper Mill' do
      let(:game) { fixture_at_action(1200, clear_cache: true) }
      let(:cpr) { game.corporation_by_id('CPR') }
      let(:auto_router) { Engine::AutoRouter.new(game) }
      let(:etrain_route) do
        etrain = cpr.trains.find { |train| train.name == 'E' }
        auto_router.path([etrain], cpr).first[etrain].first
      end

      it 'pays an E-train the bonus once' do
        auto_router.real_revenue([etrain_route])

        expect(etrain_route.revenue).to eq(430)
        expect(etrain_route.revenue_str).to include('(+$30 Mill)')
      end

      it 'does not pay an E-train passing through a mill city without its token' do
        untokened_city = etrain_route.visited_stops.find { |stop| stop.city? && !stop.tokened_by?(cpr) }
        game.hex_by_id('H19').remove_assignment!('P15')
        untokened_city.hex.assign!('P15')
        auto_router.real_revenue([etrain_route])

        expect(etrain_route.revenue_str).not_to include('Mill')
      end

      it 'pays only the last of several trains running through the mill city' do
        six_train = cpr.trains.find { |train| train.name == '6' }
        six_train_route = auto_router.path([six_train], cpr).first[six_train].first
        routes = [six_train_route, etrain_route]
        auto_router.real_revenue(routes)

        expect(routes.map(&:hexes)).to all(include(game.hex_by_id('H19')))
        expect(routes.map { |route| route.revenue_str.include?('Mill') }).to eq([false, true])
      end
    end
  end
end
