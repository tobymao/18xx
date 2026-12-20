# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE token relocation after a metropolis upgrade (§11.1.7)' do
  include G18OESpecHelpers

  def upgrade_c74!(game, entity)
    c74 = game.hex_by_id('C74')
    tile = game.tiles.find { |t| t.name == 'OE8' }
    round = enter_round!(game, game.operating_round(1))
    round.entities = [entity]
    round.instance_variable_set(:@current_operator, entity)
    act!(round, Engine::Action::LayTile.new(entity, tile: tile, hex: c74, rotation: 1))
    [c74, round]
  end

  def place_minor_on_c74!(game, minor)
    game.hex_by_id('A64').tile.cities.first.place_token(minor, minor.tokens.first, free: true)
    game.hex_by_id('C74').tile.cities.first.place_token(minor, minor.tokens[1], free: true)
    minor.spend(minor.cash - 10, game.bank)
  end

  [0, 1].each do |city_index|
    it "lets minor H relocate its station token to city #{city_index} of the yellow metropolis for free (§11.1.7)" do
      game = new_game
      minor = start_minor!(game, 'H', game.players.first, 'RU')
      place_minor_on_c74!(game, minor)
      c74, round = upgrade_c74!(game, minor)
      city = c74.tile.cities[city_index]
      regions = game.minor_floated_regions.dup
      available = game.minor_available_regions.dup
      cash = minor.cash

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::HomeToken)
      act!(round, Engine::Action::PlaceToken.new(minor, city: city, slot: 0))

      expect(city.tokened_by?(minor)).to be(true)
      expect(minor.tokens[1].city).to eq(city)
      expect(minor.tokens.first.city.hex.id).to eq('A64')
      expect(minor.cash).to eq(cash)
      expect(minor.tokens[1].price).to eq(20)
      expect(game.minor_floated_regions).to eq(regions)
      expect(game.minor_available_regions).to eq(available)
      expect(game.minor_floated_regions['H']).to eq('RU')
      expect(round.pending_tokens).to be_empty
      expect(game.log.map(&:message).last).to eq('H places a token on C74 (Sankt-Peterburg) ')
    end
  end

  it 'does not charge a major its placed token price again when relocating (§11.1.7)' do
    game = new_game
    major = start_major!(game, 'DSJ', game.players.first)
    fund!(game, major)
    game.hex_by_id('C74').tile.cities.first.place_token(major, major.tokens[1], free: true)
    c74, round = upgrade_c74!(game, major)
    city = c74.tile.cities.first
    cash = major.cash
    token_price = major.tokens[1].price

    expect(round.active_step).to be_a(Engine::Game::G18OE::Step::HomeToken)
    act!(round, Engine::Action::PlaceToken.new(major, city: city, slot: 0))

    expect(city.tokened_by?(major)).to be(true)
    expect(major.cash).to eq(cash)
    expect(major.tokens[1].city).to eq(city)
    expect(major.tokens[1].price).to eq(token_price)
  end

  it 'still rejects a city that has no open slot for a second relocated token' do
    game = new_game
    player = game.players.first
    first = start_minor!(game, 'H', player, 'RU')
    second = start_minor!(game, 'D', player, 'RU')
    game.hex_by_id('A64').tile.cities.first.place_token(first, first.tokens.first, free: true)
    game.hex_by_id('H87').tile.cities.first.place_token(second, second.tokens.first, free: true)
    game.hex_by_id('C74').tile.cities.first.place_token(first, first.tokens[1], free: true, check_tokenable: false)
    game.hex_by_id('C74').tile.cities.last.place_token(second, second.tokens[1], free: true, check_tokenable: false)
    c74, round = upgrade_c74!(game, first)
    first_city, second_city = c74.tile.cities

    act!(round, Engine::Action::PlaceToken.new(first, city: first_city, slot: 0))
    expect { act!(round, Engine::Action::PlaceToken.new(second, city: first_city, slot: 0)) }
      .to raise_error(Engine::GameError, /no token slots available/)
    act!(round, Engine::Action::PlaceToken.new(second, city: second_city, slot: 0))

    expect(first_city.tokened_by?(first)).to be(true)
    expect(second_city.tokened_by?(second)).to be(true)
  end
end
