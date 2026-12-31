# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1822Africa::Game do
  # Both triggers fire: bid boxes empty first, then a company hits max stock value.
  # Game ends at conclusion of the current OR (stock market takes precedence).
  describe '1822Africa_game_end_both' do
    it 'game end has not been triggered' do
      game = fixture_at_action(208)

      expect(game.bidbox.length).to be >= 3
      expect(game.stock_market.max_reached?).to be_falsy
      expect(game.game_end_trigger).to be_nil
      expect(game.game_ending_description).to be_nil
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game end triggered by empty bid box' do
      game = fixture_at_action(209)

      expect(game.bidbox.length).to be < 3
      expect(game.stock_market.max_reached?).to be_falsy
      expect(game.game_end_trigger).to eq(%i[bid_boxes full_or])
      expect(game.game_ending_description).to eq('Cannot refill bid boxes : Game Ends at conclusion of OR 5.2')
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game end triggered by stock market price' do
      game = fixture_at_action(237)

      expect(game.stock_market.max_reached?).to be true
      expect(game.game_end_trigger).to eq(%i[stock_market current_or])
      expect(game.game_ending_description).to eq('Company hit max stock value : Game Ends at conclusion of this OR (5.2)')
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game finished and @game_end_reason is :stock_market' do
      game = fixture_at_action(246)

      expect(game.stock_market.max_reached?).to be true
      expect(game.game_end_trigger).to eq(%i[stock_market current_or])
      expect(game.game_ending_description).to eq('Company hit max stock value')
      expect(game.finished).to be true
      expect(game.game_end_reason).to eq(:stock_market)
    end
  end

  # Only the bid boxes trigger fires; the game runs to the end of the scheduled OR.
  describe '1822Africa_game_end_bid_boxes' do
    it 'game end has not been triggered' do
      game = fixture_at_action(208)

      expect(game.bidbox.length).to be >= 3
      expect(game.stock_market.max_reached?).to be_falsy
      expect(game.game_end_trigger).to be_nil
      expect(game.game_ending_description).to be_nil
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game end triggered by empty bid box' do
      game = fixture_at_action(209)

      expect(game.bidbox.length).to be < 3
      expect(game.stock_market.max_reached?).to be_falsy
      expect(game.game_end_trigger).to eq(%i[bid_boxes full_or])
      expect(game.game_ending_description).to eq('Cannot refill bid boxes : Game Ends at conclusion of OR 5.2')
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game finished and @game_end_reason is :bid_boxes' do
      game = fixture_at_action(243)

      expect(game.game_end_trigger).to eq(%i[bid_boxes full_or])
      expect(game.game_ending_description).to eq('Cannot refill bid boxes')
      expect(game.finished).to be true
      expect(game.game_end_reason).to eq(:bid_boxes)
    end
  end

  # Only the stock market trigger fires; no bid box shortage occurs.
  describe '1822Africa_game_end_stock_market' do
    it 'game end has not been triggered' do
      game = fixture_at_action(237)

      expect(game.bidbox.length).to be >= 3
      expect(game.stock_market.max_reached?).to be_falsy
      expect(game.game_end_trigger).to be_nil
      expect(game.game_ending_description).to be_nil
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game end triggered by stock market price' do
      game = fixture_at_action(238)

      expect(game.stock_market.max_reached?).to be true
      expect(game.game_end_trigger).to eq(%i[stock_market current_or])
      expect(game.game_ending_description).to eq('Company hit max stock value : Game Ends at conclusion of this OR (5.2)')
      expect(game.finished).to be false
      expect(game.game_end_reason).to be_nil
    end

    it 'game finished and @game_end_reason is :stock_market' do
      game = fixture_at_action(245)

      expect(game.stock_market.max_reached?).to be true
      expect(game.game_end_trigger).to eq(%i[stock_market current_or])
      expect(game.game_ending_description).to eq('Company hit max stock value')
      expect(game.finished).to be true
      expect(game.game_end_reason).to eq(:stock_market)
    end
  end

  describe 'P6 recycled train' do
    let(:game) { described_class.new(%w[a b c], seed: 1) }
    let(:p6) { game.company_by_id('P6') }
    let(:minor_4) { game.corporation_by_id('4') }
    let(:minor_6) { game.corporation_by_id('6') }

    before do
      [minor_4, minor_6].each_with_index do |minor, index|
        minor.owner = game.players[index]
        minor.ipoed = true
        minor.floated = true
        minor.share_price = game.stock_market.par_prices.find { |price| price.price == 50 }
        game.bank.spend(500, minor)
      end

      p6.owner = minor_6
      minor_6.companies << p6

      rusted_train = game.depot.trains.find { |train| train.name == 'L' }
      rusted_train.variant = '2'
      rusted_train.owner = minor_4
      minor_4.trains << rusted_train
      game.rust(rusted_train)

      game.phase.next! until game.phase.name == '3'
    end

    def buy_train_step
      game.instance_variable_set(:@round, game.send(:new_operating_round, 1))
      game.round.steps.find { |step| step.is_a?(Engine::Game::G1822Africa::Step::BuyTrain) }
    end

    it 'can be bought by another corporation after P6 buys it' do
      expect(game.company_choices(p6, :buy_train)).to include('2' => 'Buy 2 for A100')

      game.company_made_choice(p6, '2', :buy_train)

      train = minor_6.trains.find { |train| train.name == '2R' }

      expect(train.buyable).to be(true)
      expect(game.depot.other_trains(minor_4)).to include(train)
      expect(buy_train_step.buyable_trains(minor_4)).to include(train)
    end
  end

  describe 'P14 (Gold Mine)' do
    it 'places its own token without adding a station to the owning corporation or replacing another token' do
      game = described_class.new(%w[a b c], seed: 1)
      game.phase.next! until game.phase.name == '3'

      ear = game.corporation_by_id('EAR')
      war = game.corporation_by_id('WAR')
      share_price = game.stock_market.par_prices.find { |price| price.price == 50 }
      [ear, war].each do |corporation|
        corporation.owner = game.players[0]
        corporation.ipoed = true
        corporation.floated = true
        corporation.share_price = share_price
        game.bank.spend(1000, corporation)
      end
      game.place_home_token(ear)
      game.place_home_token(war)

      gold_mine = game.company_by_id('P14')
      gold_mine.owner = ear
      ear.companies << gold_mine

      city = game.hex_by_id('A7').tile.cities.first
      city.remove_all_reservations!
      war_token = city.tokens.compact.first
      ear_tokens = ear.tokens.dup

      game.instance_variable_set(:@round, game.send(:new_operating_round, 1))
      game.round.goto_entity!(ear)
      game.round.instance_variable_set(:@current_operator, ear)
      game.round.process_action(Engine::Action::Pass.new(ear)) until game.round.active_step.respond_to?(:process_place_token)

      game.process_action(Engine::Action::PlaceToken.new(gold_mine, city: city, tokener: ear))

      expect(game.exception).to be_nil
      expect(city.tokens.compact).to eq([game.gold_mine_token, war_token])
      expect(game.gold_mine_token.corporation).to eq(game.gold_mine_corp)
      expect(game.gold_mine_token.hex).to eq(city.hex)
      expect(war_token.corporation).to eq(war)
      expect(ear.tokens).to eq(ear_tokens)
      expect(gold_mine.closed?).to be true
    end
  end
end
