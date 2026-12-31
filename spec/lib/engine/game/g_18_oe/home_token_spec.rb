# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE home token and displaced tokens (§11.1.9)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:metropolis) { game.hex_by_id('C74') }

  before { metropolis.tile.reservations.clear }

  def pending_replacement!(round, entity, token, city_index)
    token.remove!
    round.pending_tokens << { entity: entity, hexes: [metropolis], token: token }
    act!(round, Engine::Action::PlaceToken.new(entity, city: metropolis.tile.cities[city_index], slot: 0,
                                                       tokener: entity))
  end

  it 're-places a minor non-home token on a metropolis tile without claiming track rights or charging again' do
    minor = start_minor!(game, 'H', player, 'AH')
    home = game.hex_by_id('B67').tile.cities.first
    home.place_token(minor, minor.tokens.first, free: true)
    metropolis.tile.cities[1].place_token(minor, minor.tokens[1], free: true)
    minor.spend(minor.cash, game.bank)
    round = enter_round!(game, game.operating_round(1))

    pending_replacement!(round, minor, minor.tokens[1], 0)

    expect(metropolis.tile.cities[0].tokened_by?(minor)).to be(true)
    expect(minor.cash).to eq(0)
    expect(minor.tokens[1].price).to eq(20)
    expect(game.minor_floated_regions['H']).to eq('AH')
  end

  it 're-places a railroad non-home token on a metropolis tile without charging again' do
    regional = start_regional!(game, 'LNWR', player)
    metropolis.tile.cities[0].place_token(regional, regional.tokens[1], free: true)
    regional.spend(regional.cash, game.bank)
    round = enter_round!(game, game.operating_round(1))

    pending_replacement!(round, regional, regional.tokens[1], 1)

    expect(metropolis.tile.cities[1].tokened_by?(regional)).to be(true)
    expect(regional.cash).to eq(0)
    expect(regional.tokens[1].price).to eq(20)
  end
end
