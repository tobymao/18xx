# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1877::Game do
  describe '1877Venezuela_game_end_bankrupt' do
    def buy_train(game, corporation_id, train_id)
      train = game.train_by_id(train_id)
      corporation = game.corporation_by_id(corporation_id)
      game.process_action(Engine::Action::BuyTrain.new(corporation, train: train, price: train.price))
    end

    it 'refuses a train owned by another corporation in the stock round' do
      game = fixture_at_action(41, clear_cache: true)
      seller = game.corporation_by_id('BPC')

      expect(buy_train(game, 'BSC', '2-0').exception).to be_a(Engine::GameError)
      expect(game.exception.message).to eq('Not a buyable train')
      expect(game.train_by_id('2-0').owner).to eq(seller)
    end

    it 'refuses a train that is not available from the depot yet' do
      game = fixture_at_action(13, clear_cache: true)

      expect(buy_train(game, 'BPC', '3-0').exception).to be_a(Engine::GameError)
      expect(game.exception.message).to eq('Not a buyable train')
      expect(game.train_by_id('3-0').owner).to eq(game.depot)
    end

    it 'accepts the train on offer' do
      game = fixture_at_action(41, clear_cache: true)

      expect(buy_train(game, 'BSC', '2-2').exception).to be_nil
      expect(game.train_by_id('2-2').owner).to eq(game.corporation_by_id('BSC'))
    end
  end
end
