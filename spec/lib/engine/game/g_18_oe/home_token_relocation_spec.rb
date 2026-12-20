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
      start_minor!(game, 'D', game.players.first, 'RU')
      place_minor_on_c74!(game, minor)
      c74, round = upgrade_c74!(game, minor)
      city = c74.tile.cities[city_index]
      regions = game.minor_floated_regions.dup
      available = game.minor_available_regions.dup
      cash = minor.cash

      expect(available).not_to have_key('RU')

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

  it 'does not charge a major its placed token price again when relocating (§11.1.7, B-04)' do
    game = new_game
    major = start_major!(game, 'DSJ', game.players.first)
    token = major.tokens[5]
    game.hex_by_id('C74').tile.cities.first.place_token(major, token, free: true)
    major.spend(major.cash - 55, game.bank)
    c74, round = upgrade_c74!(game, major)
    city = c74.tile.cities.first

    expect(token.price).to eq(80)
    expect(major.cash).to eq(55)
    expect(round.active_step).to be_a(Engine::Game::G18OE::Step::HomeToken)
    act!(round, Engine::Action::PlaceToken.new(major, city: city, slot: 0))

    expect(city.tokened_by?(major)).to be(true)
    expect(major.cash).to eq(55)
    expect(token.city).to eq(city)
    expect(token.price).to eq(80)
  end

  it 'does not charge a major with enough cash its token price again when relocating (§11.1.7)' do
    game = new_game
    major = start_major!(game, 'DSJ', game.players.first)
    token = major.tokens[5]
    game.hex_by_id('C74').tile.cities.first.place_token(major, token, free: true)
    fund!(game, major, 300)
    c74, round = upgrade_c74!(game, major)
    city = c74.tile.cities.first
    cash = major.cash

    act!(round, Engine::Action::PlaceToken.new(major, city: city, slot: 0))

    expect(city.tokened_by?(major)).to be(true)
    expect(major.cash).to eq(cash)
    expect(token.price).to eq(80)
  end

  it 'leaves a reserved home position for an unfloated regional without blocking relocation (§11.1.9)' do
    game = new_game
    minor = start_minor!(game, 'H', game.players.first, 'RU')
    place_minor_on_c74!(game, minor)
    c74, round = upgrade_c74!(game, minor)
    msp = game.corporation_by_id('MSP')
    first_city, second_city = c74.tile.cities

    expect(c74.tile.reserved_by?(msp)).to be(true)
    act!(round, Engine::Action::PlaceToken.new(minor, city: first_city, slot: 0))

    expect(first_city.tokened_by?(minor)).to be(true)
    expect(second_city.get_slot(msp)).not_to be_nil
    expect(second_city.tokenable?(msp, free: true)).to be(true)
    expect(c74.tile.reserved_by?(msp)).to be(true)
  end

  it 'does not relocate a token into a city reserved for another home token' do
    game = new_game
    minor = start_minor!(game, 'H', game.players.first, 'RU')
    place_minor_on_c74!(game, minor)
    msp = game.corporation_by_id('MSP')
    game.hex_by_id('C74').tile.cities.last.add_reservation!(msp)
    c74, round = upgrade_c74!(game, minor)
    open_city, reserved_city = c74.tile.cities

    expect { act!(round, Engine::Action::PlaceToken.new(minor, city: reserved_city, slot: 0)) }
      .to raise_error(Engine::GameError, /no token slots available/)
    act!(round, Engine::Action::PlaceToken.new(minor, city: open_city, slot: 0))

    expect(open_city.tokened_by?(minor)).to be(true)
    expect(reserved_city.tokened_by?(minor)).to be(false)
    expect(reserved_city.reserved_by?(msp)).to be(true)
  end

  it 'keeps a free token free when relocating (§11.1.7)' do
    game = new_game(%w[a b c], optional_rules: [:aggressive_game])
    regional = start_regional!(game, 'MSP', game.players.first)
    token = regional.tokens.first
    c74, round = upgrade_c74!(game, regional)
    city = c74.tile.cities.first
    cash = regional.cash

    expect(token.price).to eq(0)
    expect(round.active_step).to be_a(Engine::Game::G18OE::Step::HomeToken)
    act!(round, Engine::Action::PlaceToken.new(regional, city: city, slot: 0))

    expect(city.tokened_by?(regional)).to be(true)
    expect(regional.cash).to eq(cash)
    expect(token.city).to eq(city)
    expect(token.price).to eq(0)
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
