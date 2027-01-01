# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18USA::Game do
  it 'does not carry subsidy home hexes or resources over to other games' do
    first = described_class.new(%w[a b c], seed: 3)
    first.add_subsidy(first.corporations.first, first.hex_by_id('D6'))
    second = described_class.new(%w[a b c], seed: 4)
    %w[B14 D6].each { |hex_id| second.add_subsidy(second.corporations.first, second.hex_by_id(hex_id)) }
    boomtown, resource = %w[S8 S16].map { |id| second.company_by_id(id).all_abilities.first }

    expect(boomtown.hexes).to eq(['B14'])
    expect(resource.hexes).to eq(described_class::COAL_HEXES)
    expect(resource.tiles).to eq([described_class::RESOURCE_LABELS[:coal]])
  end

  describe 'resource tiles' do
    let(:game) { described_class.new(%w[a b c], seed: 1) }

    def icon_names(tile)
      tile.icons.map(&:name)
    end

    it 'show the same icons as the map' do
      tiles = game.all_tiles.uniq(&:name).select { |tile| tile.name.match?(/coal|ore|oil/) }

      aggregate_failures do
        expect(tiles.size).to eq(48)
        tiles.each do |tile|
          resources = %i[coal ore oil].select { |resource| tile.name.include?(resource.to_s) }

          expect(icon_names(tile)).to eq(described_class::RESOURCE_ICONS.values_at(*resources))
          expect(tile.label).to be_nil
          expect(game.tile_resources(tile)).to eq(resources)
        end
      end
    end

    it 'keep a single icon when laid and upgraded' do
      hex = game.hex_by_id('E19')
      expect(icon_names(hex.tile)).to eq(['coalcar'])

      %w[7coal 81coal 544coal].each do |name|
        hex.lay(game.tile_by_name(name))
        expect(icon_names(hex.tile)).to eq(['coalcar'])
      end
    end

    it 'leave resource hexes open to plain track' do
      hex = game.hex_by_id('E19')
      expect(game.upgrades_to_correct_label?(hex.tile, game.tile_by_name('7'))).to be_truthy

      hex.lay(game.tile_by_name('7'))
      expect(game.tile_resources(hex.tile)).to be_empty
    end

    it 'upgrade only to tiles with the same resources' do
      hex = game.hex_by_id('E19')
      hex.lay(game.tile_by_name('7coal'))
      coal = hex.tile

      expect(game.upgrades_to_correct_label?(coal, game.tile_by_name('81coal'))).to be_truthy
      %w[81 81oil 81coaloil].each do |name|
        expect(game.upgrades_to_correct_label?(coal, game.tile_by_name(name))).to be_falsey
      end
    end
  end

  describe 109_372 do
    def lay_tile(game, corporation, hex_id, tile_name, rotation)
      hex = game.hex_by_id(hex_id)
      tile = game.round.active_step.upgradeable_tiles(corporation, hex).find { |t| t.name == tile_name }
      game.process_action(Engine::Action::LayTile.new(corporation, tile: tile, hex: hex, rotation: rotation))
      game.maybe_raise!
    end

    context 'when the home city is yellow' do
      let(:game) { fixture_at_action(907, clear_cache: true) }
      let(:up) { game.corporation_by_id('UP') }
      let(:i25) { game.hex_by_id('I25') }

      before do
        allow(game).to receive(:home_hex_for).and_call_original
        allow(game).to receive(:home_hex_for).with(up).and_return(i25)
      end

      it 'lets a new corporation upgrade its home to brown as a free tile action' do
        expect(game.round.active_step.upgradeable_tiles(up, i25).map(&:name)).to include('448')

        lay_tile(game, up, 'I25', '448', 0)

        expect(i25.tile.name).to eq('448')
        expect(up.cash).to eq(650)
        expect(game.round.num_laid_track).to eq(0)
        expect(game.round.active_step).to be_a(Engine::Game::G18USA::Step::Track)
      end
    end

    context 'when the home city is green' do
      let(:game) { fixture_at_action(831, clear_cache: true) }
      let(:gn) { game.corporation_by_id('GN') }

      before { allow(gn).to receive(:operated?).and_return(false) }

      it 'lets a new corporation upgrade its home to brown as a free tile action' do
        lay_tile(game, gn, 'D14', '63', 1)

        expect(game.hex_by_id('D14').tile.name).to eq('63')
        expect(gn.cash).to eq(0)
        expect(game.round.num_laid_track).to eq(0)
        expect(game.round.active_step).to be_a(Engine::Game::G18USA::Step::Track)
        expect(game.round.active_step.actions(gn)).to include('lay_tile')
      end

      it 'keeps the free home upgrade available after the normal tile lays are used' do
        lay_tile(game, gn, 'D12', '9', 1)
        game.process_action(Engine::Action::TakeLoan.new(gn, loan: game.loans[0]))
        game.maybe_raise!
        lay_tile(game, gn, 'F14', '9', 2)

        step = game.round.active_step
        expect(step).to be_a(Engine::Game::G18USA::Step::Track)
        expect(step.available_hex(gn, game.hex_by_id('D14'))).to be_truthy

        lay_tile(game, gn, 'D14', '63', 1)

        expect(game.hex_by_id('D14').tile.name).to eq('63')
        expect(gn.cash).to eq(80)
        expect(game.round.active_step).not_to be_a(Engine::Game::G18USA::Step::Track)
      end
    end

    context 'when the Free Station subsidy tries to place a token on the Company Town' do
      let(:game) { fixture_at_action(369, clear_cache: true) }
      let(:s9) { game.company_by_id('S9') }
      let(:company_town) { game.hex_by_id('F18') }

      it 'refuses the token placement' do
        step = game.round.steps.find { |s| s.is_a?(Engine::Game::G18USA::Step::SpecialToken) }
        expect(step.available_hex(s9, company_town)).to be_falsy

        action = Engine::Action::PlaceToken.new(s9, city: company_town.tile.cities.first, slot: true, tokener: s9.owner)
        expect { game.process_action(action).maybe_raise! }.to raise_error(Engine::GameError, 'Cannot place token on F18')
        expect(company_town.tile.cities.first.tokens.map { |t| t.corporation.id }).to eq(%w[N SR])
        expect(s9).not_to be_closed
      end
    end

    context 'resource tile revenue' do
      let(:game) { fixture_at_action(244, clear_cache: true) }

      it 'shows the correct revenue for every resource tile' do
        expected = {
          %w[7oil 8oil 9oil 80oil 81oil 82oil 83oil 544oil 545oil 546oil] => [{ yellow: 10, brown: 20 }],
          %w[60oil X17oil] => [20],
          %w[7coaloil 8coaloil 9coaloil 80coaloil 81coaloil 82coaloil 83coaloil 544coaloil 545coaloil 546coaloil] =>
            [{ yellow: 20, brown: 30 }],
          %w[60coaloil X17coaloil] => [30],
          %w[7coal 8coal 9coal 80coal 81coal 82coal 83coal 544coal 545coal 546coal 60coal X17coal] => [10],
          %w[7ore10 8ore10 9ore10] => [10],
          %w[7ore20 8ore20 9ore20] => [20],
          %w[7coalore10 8coalore10 9coalore10] => [20],
          %w[7coalore20 8coalore20 9coalore20] => [30],
        }

        aggregate_failures do
          expected.each do |names, revenue|
            names.each do |name|
              expect(game.tile_by_name(name).revenue_to_render).to eq(revenue)
            end
          end
        end
      end

      it 'pays only $10 for a brown oil tile before phase 5' do
        expect(game.phase.tiles).not_to include(:brown)

        hex = game.hex_by_id('H4')
        hex.lay(game.tile_by_name('544oil').rotate!(1))
        game.graph.clear
        game.jump_graph.clear

        train = game.corporation_by_id('NYC').trains.find { |t| t.name == '2' }
        route = Engine::Route.new(game, game.phase, train, connection_hexes: [%w[H8 H6 H4 I5]])

        expect(route.revenue).to eq(80)
      end
    end
  end
end
