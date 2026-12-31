# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1866::Game do
  it 'does not add home hexes to Austro-Hungary for each game created' do
    first, second = Array.new(2) { described_class.new(%w[a b c]).corporation_by_id('AHE').coordinates.dup }

    expect(second).to eq(first)
  end

  def move_to_close_cell(game, corporation, loans: 0)
    row = corporation.share_price.coordinates[0]
    game.stock_market.move(corporation, [row, 0], force: true)
    loans.times { corporation.loans << game.loans.pop }
  end

  def process_pass_until_turn_ends(game, corporation)
    while game.current_entity == corporation && game.round.actions_for(corporation).include?('pass')
      game.process_action(Engine::Action::Pass.new(corporation)).maybe_raise!
    end
  end

  def expect_restartable_corporation(game, id, home_hex, name)
    corporation = game.corporation_by_id(id)
    expect(game.corporations).to include(corporation)
    expect(corporation).not_to be_closed
    expect(corporation.ipoed).to be(false)
    expect(corporation.share_price).to be_nil
    expect(corporation.loans).to be_empty
    expect(corporation.cash).to eq(0)
    expect(corporation.trains).to be_empty
    expect(corporation.share_holders).to eq(corporation => 100)
    home_token = corporation.tokens.first
    expect(home_token.hex.name).to eq(home_hex)
    expect(home_token.used).to be(true)
    home_occupied = game.hex_by_id(home_hex).tile.cities.any? do |city|
      city.tokens.any? { |t| t&.corporation == corporation }
    end
    expect(home_occupied).to be(true)
    messages = game.log.map(&:message)
    expect(messages).not_to include("#{name} closes")
    expect(messages).to include("#{name} have share price of £0, and will close")
  end

  describe 268_711 do
    it 'does not let a national run through a hex outside its region' do
      game = fixture_at_action(917)
      de = game.corporation_by_id('DE')
      route = Engine::Route.new(
        game,
        game.phase,
        de.trains.first,
        routes: [],
        connection_hexes: [%w[E17 E15], %w[E15 F14 G15], %w[G15 H16 H18 G19]],
      )

      expect { route.revenue }.to raise_error(Engine::GameError, 'Nationals can only run within its region')
    end

    it 'closes and resets a public company at £0 when it buys the first 5 train' do
      game = fixture_at_action(713, clear_cache: true)
      corporation = game.corporation_by_id('SB')
      move_to_close_cell(game, corporation, loans: 1)
      train = game.depot.upcoming.find { |t| t.name == '5' }
      game.process_action(
        Engine::Action::BuyTrain.new(corporation, train: train, price: train.price, variant: train.name)
      ).maybe_raise!

      expect(game.phase.name).to eq('5')
      process_pass_until_turn_ends(game, corporation)
      expect(game.log.map(&:message)).to include('The bank settles SB loans of value £200')
      expect_restartable_corporation(game, 'SB', 'N22', 'SB')
    end

    it 'resets a public company at £0 that is last to run when it buys the first 5 train' do
      game = fixture_at_action(713, clear_cache: true)
      corporation = game.corporation_by_id('SB')
      move_to_close_cell(game, corporation, loans: 1)
      round = game.round
      entities = round.instance_variable_get(:@entities)
      originals = round.instance_variable_get(:@entities_orginal)
      entities << entities.delete(corporation)
      originals << originals.delete_at(originals.index { |e| e[:id] == 'SB' })
      round.instance_variable_set(:@entity_index, entities.size - 1)
      train = game.depot.upcoming.find { |t| t.name == '5' }
      game.process_action(
        Engine::Action::BuyTrain.new(corporation, train: train, price: train.price, variant: train.name)
      ).maybe_raise!

      process_pass_until_turn_ends(game, corporation)
      expect(game.round.round_num).to eq(8)
      expect_restartable_corporation(game, 'SB', 'N22', 'SB')

      player = game.current_entity
      expect(player.player?).to be(true)
      reset_corporation = game.corporation_by_id('SB')
      expect(game.round.actions_for(player)).to include('par')
      share_price = game.round.active_step.get_par_prices(player, reset_corporation).last
      expect(share_price).not_to be_nil
      game.process_action(
        Engine::Action::Par.new(player, corporation: reset_corporation, share_price: share_price)
      ).maybe_raise!
      expect(reset_corporation.ipoed).to be(true)
      expect(reset_corporation.owner).to eq(player)
      expect(reset_corporation.share_holders[player]).to eq(40)
    end
  end

  describe '1866_game_end_stock_market_st' do
    it 'closes and resets a public company at £0 before phase 5' do
      game = fixture_at_action(845, clear_cache: true)
      corporation = game.corporation_by_id('BY')
      move_to_close_cell(game, corporation, loans: 3)
      train = game.depot.upcoming.find { |t| t.name == '4' }
      game.process_action(
        Engine::Action::BuyTrain.new(corporation, train: train, price: train.price, variant: train.name)
      ).maybe_raise!

      expect(game.phase.name).to eq('4')
      process_pass_until_turn_ends(game, corporation)
      expect(game.log.map(&:message)).to include('The bank settles BY loans of value £300')
      expect_restartable_corporation(game, 'BY', 'K19', 'BY')
    end

    it 'closes and resets a public company at £0 after phase 5' do
      game = fixture_at_action(885, clear_cache: true)
      corporation = game.corporation_by_id('GL')
      move_to_close_cell(game, corporation, loans: 2)

      expect(game.phase.name).to eq('5')
      process_pass_until_turn_ends(game, corporation)
      expect(game.log.map(&:message)).to include('The bank settles GL loans of value £200')
      expect_restartable_corporation(game, 'GL', 'I11', 'GL')
    end
  end
end
