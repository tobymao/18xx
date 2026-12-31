# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:acl) { game.corporation_by_id('ACL') }
    let(:medium_city) { game.hex_by_id('H6') }
    let(:ordinary_town) { game.hex_by_id('B18') }
    let(:step) { game.round.steps.find { |s| s.is_a?(Game::G1832::Step::Track) } }

    def tile_named(name)
      game.tiles.find { |t| t.name == name }
    end

    def lay(name, hex, rotation = 0)
      step.process_lay_tile(Action::LayTile.new(acl, tile: tile_named(name), hex: hex, rotation: rotation))
    end

    before do
      game.send(:next_round!)
      game.par_corporation(acl, game.stock_market.par_prices.find { |p| p.price == 100 })
      acl.ipoed = true
      acl.floated = true
      game.share_pool.buy_shares(game.players.first, ShareBundle.new([acl.presidents_share]), exchange: :free)
      game.bank.spend(1000, acl)
      game.instance_variable_set(:@round, game.send(:new_operating_round))
      allow(game).to receive(:loading).and_return(true)
    end

    it 'treats the hexes printed with a circled town as medium cities' do
      expect(%w[D8 F14 G9 G11 H6 L14].map { |id| game.medium_city?(game.hex_by_id(id)) }).to all(be(true))
      expect(game.medium_city?(ordinary_town)).to be(false)
    end

    describe 'the first yellow tile on a medium city' do
      it 'is marked as a boomtown' do
        lay('3', medium_city)

        expect(medium_city.assigned?('boomtown')).to be(true)
      end

      it 'is not marked on an ordinary town' do
        lay('3', ordinary_town)

        expect(ordinary_town.assigned?('boomtown')).to be(false)
      end

      it 'has the marker image the map draws' do
        expect(Game::G1832::Game::ASSIGNMENT_TOKENS['boomtown']).to eq('/icons/1832/boomtown_token.svg')
        expect(File.exist?("public#{Game::G1832::Game::ASSIGNMENT_TOKENS['boomtown']}")).to be(true)
      end
    end

    describe 'upgrading a boomtown' do
      before do
        game.phase.next!
        lay('3', medium_city)
      end

      it 'may go to a yellow large city or a green town' do
        names = step.potential_tiles(acl, medium_city).map(&:name)

        expect(names).to include('5', '141', '142', '143')
        expect(names).not_to include('6', '57')
      end

      it 'is not offered a yellow city on an ordinary town' do
        lay('3', ordinary_town)

        expect(step.potential_tiles(acl, ordinary_town).map(&:name)).not_to include('5')
      end

      it 'loses the marker when it becomes a yellow city' do
        game.round.instance_variable_set(:@num_laid_track, 0)
        lay('5', medium_city)

        expect(medium_city.tile.name).to eq('5')
        expect(medium_city.assigned?('boomtown')).to be(false)
      end

      it 'loses the marker when it becomes a green town' do
        game.round.instance_variable_set(:@num_laid_track, 0)
        lay('141', medium_city)

        expect(medium_city.tile.name).to eq('141')
        expect(medium_city.assigned?('boomtown')).to be(false)
      end

      it 'follows the normal upgrade path once it is a yellow city' do
        game.round.instance_variable_set(:@num_laid_track, 0)
        lay('5', medium_city)

        expect(step.potential_tiles(acl, medium_city).map(&:color).uniq).to eq([:green])
      end
    end

    describe 'removing the private company tokens' do
      it 'leaves the boomtown marker where it is' do
        lay('3', medium_city)
        game.hex_by_id('G17').assign!('P3')

        expect { game.event_remove_tokens! }.not_to raise_error

        expect(medium_city.assigned?('boomtown')).to be(true)
        expect(game.hex_by_id('G17').assigned?('P3')).to be(false)
      end
    end

    describe 'the tile manifest' do
      it 'lists the yellow city tile a yellow town can become on a medium city' do
        expect(game.all_potential_upgrades(tile_named('3'), tile_manifest: true).map(&:name)).to include('5', '141')
        expect(game.all_potential_upgrades(tile_named('4'), tile_manifest: true).map(&:name)).to include('57', '141')
        expect(game.all_potential_upgrades(tile_named('58'), tile_manifest: true).map(&:name)).to include('6', '144')
      end
    end
  end
end
