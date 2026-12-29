# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1828::Game do
    let(:players) { %w[a b c] }
    let(:game) { Game::G1828::Game.new(players, seed: 42) }
    let(:player) { game.players.first }
    let(:erie) { game.corporation_by_id('ERIE') }
    let(:other) { game.corporation_by_id('IC') }
    let(:hex) { game.hex_by_id('E15') }

    def next_or!
      loop do
        game.send(:next_round!)
        game.round.setup
        break if game.round.is_a?(Round::Operating)
      end
      game.round
    end

    def float_corporation!(corporation, price)
      player.set_cash(10_000, game.bank)
      game.par_corporation(corporation, game.par_prices.find { |p| p.price == price })
      float_corporation_shares!(corporation)
      corporation
    end

    def float_corporation_shares!(corporation)
      until corporation.floated?
        share = corporation.shares.find { |s| s.owner != player && s.owner.corporation? } || corporation.shares.first
        game.share_pool.buy_shares(player, share)
      end
    end

    def lay_e15!(entity, tile_name: '59-0', rotation: 2)
      game.instance_variable_set(:@loading, true)
      game.process_action(Action::LayTile.new(entity, tile: game.tile_by_id(tile_name), hex: hex, rotation: rotation))
    ensure
      game.instance_variable_set(:@loading, false)
    end

    def choose_city!(game, entity, city_index)
      hex = game.hex_by_id('E15')
      game.process_action(Action::PlaceToken.new(entity, city: hex.tile.cities[city_index], slot: 0))
    end

    it 'offers Erie the home token choice when another corporation lays E15 after Erie floats' do
      float_corporation!(erie, 67)
      float_corporation!(other, 79)
      next_or!
      expect(game.round.current_entity).to eq(other)

      lay_e15!(other)

      expect(game.exception).to be_nil
      expect(game.round.active_step).to be_a(Step::HomeToken)
      expect(game.round.current_entity).to eq(erie)
      expect(game.round.pending_tokens.size).to eq(1)
      pending = game.round.pending_tokens.first
      expect(pending[:entity]).to eq(erie)
      expect(pending[:token]).to eq(erie.tokens.first)
      expect(pending[:hexes]).to eq([hex])

      choose_city!(game, erie, 1)

      expect(hex.tile.cities[1].tokened_by?(erie)).to be true
      expect(hex.tile.cities[0].tokened_by?(erie)).to be false
      expect(hex.tile.reservations).to be_empty
      expect(erie.tokens.first.used).to be true
      expect(game.round.pending_tokens).to be_empty
      expect(game.round.active_step).not_to be_a(Step::HomeToken)
    end

    it 'does not prompt Erie when another corporation lays E15 before Erie floats' do
      game.par_corporation(erie, game.par_prices.find { |p| p.price == 67 })
      erie.ipoed = true
      float_corporation!(other, 79)
      next_or!
      expect(game.round.current_entity).to eq(other)

      lay_e15!(other)

      expect(game.exception).to be_nil
      expect(game.round.pending_tokens).to be_empty
      expect(game.round.active_step).not_to be_a(Step::HomeToken)
      expect(erie.tokens.first.used).to be false
    end

    context '23366' do
      it 'offers a floated system containing Erie the home token choice without placing its other home token' do
        game = fixture_at_action(656, clear_cache: true)
        system = game.corporation_by_id('NKP-ERIE')
        other = game.corporation_by_id('GT-IC')
        hex = game.hex_by_id('E15')
        tile = game.tiles.find { |t| t.name == '59' }
        expect(game.round.current_entity).to eq(other)
        expect(system.floated?).to be true
        expect(system.operated?).to be false

        game.instance_variable_set(:@loading, true)
        game.process_action(Action::LayTile.new(other, tile: tile, hex: hex, rotation: 4))
        game.instance_variable_set(:@loading, false)

        expect(game.round.active_step).to be_a(Step::HomeToken)
        expect(game.round.current_entity).to eq(system)
        expect(game.round.pending_tokens.size).to eq(1)
        pending = game.round.pending_tokens.first
        expect(pending[:entity]).to eq(system)
        expect(pending[:hexes]).to eq([hex])
        expect(pending[:token].corporation).to eq(system)
        expect(game.hex_by_id('F10').tile.cities.any? { |city| city.tokened_by?(system) }).to be false

        choose_city!(game, system, 1)

        expect(hex.tile.cities[1].tokened_by?(system)).to be true
        expect(hex.tile.cities[0].tokened_by?(system)).to be false
        expect(hex.tile.reservations).to be_empty
        expect(game.round.pending_tokens).to be_empty

        game.place_home_token(system)

        expect(hex.tile.cities[1].tokened_by?(system)).to be true
        expect(game.hex_by_id('F10').tile.cities.any? { |city| city.tokened_by?(system) }).to be true
        expect(game.round.pending_tokens).to be_empty
      end
    end
  end
end
