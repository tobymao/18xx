# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 221_982 do
    it 'resets a closed company to the city its home moved to after an upgrade' do
      game = fixture_at_action(303, clear_cache: true)
      hex = game.hex_by_id('C5')
      dgn = game.corporation_by_id('DGN')
      phx = game.corporation_by_id('PHX')

      expect(hex.tile.name).to eq('X2')
      expect(hex.tile.cities.size).to eq(2)
      expect(hex.tile.cities.first.tokened_by?(phx)).to be(true)

      game.close_corporation_with_reset(phx)

      phx = game.corporation_by_id('PHX')
      expect(phx).not_to be_closed
      expect(hex.tile.cities.first.reserved_by?(phx)).to be(true)

      game.instance_variable_set(:@round, game.stock_round)
      game.round.setup
      player = game.current_entity
      share_price = game.stock_market.par_prices.find { |price| price.price == 50 }
      game.process_action(
        Engine::Action::Par.new(player, corporation: phx, share_price: share_price)
      ).maybe_raise!

      game.place_home_token(phx)

      expect(phx.tokens.first.city).to eq(hex.tile.cities.first)
      expect(hex.tile.cities.first.tokened_by?(phx)).to be(true)
      expect(hex.tile.cities.first.tokened_by?(dgn)).to be(true)
    end
  end
end
