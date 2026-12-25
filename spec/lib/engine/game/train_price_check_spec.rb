# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::Base do
    def fixture_data(fixture)
      JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json"))
    end

    def submit(fixture, action_id, changes = {}, mode = :add_auto_actions)
      data = fixture_data(fixture)
      action = data['actions'].find { |a| a['id'] == action_id }.except('auto_actions').merge(changes).compact
      game = Engine::Game.load(data, at_action: action_id - 1)
      game.process_action(action, mode => true)
    end

    def train_discount(**opts)
      Engine::Ability::TrainDiscount.new(type: :train_discount, discount: 0.1, trains: ['2'], **opts)
    end

    describe 'new train purchases' do
      {
        'at the list price' => ['1889/314', 24],
        'in exchange for an older train' => ['1889/314', 437],
        'with the discount of a company' => ['18AL/4714', 233],
        'with the discount of a company a player owns' => ['1848/1848_hotseat_game', 273],
        'with the discount of the corporation' => ['18Norway/18_norway_buy_ship', 22],
        'at any price from another corporation' => ['1889/314', 163],
      }.each do |description, (fixture, action_id)|
        it "accepts a train #{description}" do
          expect(submit(fixture, action_id).exception).to be_nil
        end
      end

      {
        'a lower price' => ['1889/314', 24, { 'price' => 1 }],
        'a price of zero' => ['1889/314', 24, { 'price' => 0 }],
        'a negative price' => ['1889/314', 24, { 'price' => -500 }],
        'a higher price' => ['1889/314', 24, { 'price' => 81 }],
        'a price that is not a number' => ['1889/314', 24, { 'price' => '80' }],
        'an unknown variant' => ['1889/314', 24, { 'variant' => 'D' }],
        'a lower price for an exchange' => ['1889/314', 437, { 'price' => 1 }],
        'the exchange price without an exchange' => ['1889/314', 437, { 'exchange' => nil }],
        'an exchange for a train the corporation does not own' => ['1889/314', 437, { 'exchange' => '4-0' }],
        'an exchange for another copy of the train' => ['1822/33845', 262, { 'train' => 'L-1' }],
        'the exchange price of another variant' => ['1822/33845', 262, { 'variant' => 'L' }],
        'an exchange for a train without a discount' => ['1889/314', 24, { 'exchange' => '2-1' }],
        'a price below the discount of a company' => ['18AL/4714', 233, { 'price' => 1 }],
        'a price below the discount of the corporation' => ['18Norway/18_norway_buy_ship', 22, { 'price' => 1 }],
        'the list price when the corporation has a discount' => ['18Norway/18_norway_buy_ship', 22, { 'price' => 80 }],
      }.each do |description, (fixture, action_id, changes)|
        it "refuses #{description}" do
          game = submit(fixture, action_id, changes)

          expect(game.exception).to be_a(GameError)
          expect(game.exception.message).to start_with('Cannot buy a')
          expect(game.last_game_action_id).to eq(action_id - 1)
        end
      end

      it 'refuses a lower price when the server validates the action' do
        game = submit('1889/314', 24, { 'price' => 1 }, :validate_auto_actions)

        expect(game.exception.message).to eq('Cannot buy a 2 train for ¥1')
      end
    end

    context 'with a discarded train in 18CO' do
      let(:game) { Engine::Game.load(fixture_data('18CO/18CO_game_end_bankrupt'), at_action: 71) }
      let(:entity) { game.current_entity }
      let(:train) { game.corporations.reject { |c| c == entity }.flat_map(&:trains).first }

      before { game.depot.reclaim_train(train) }

      def buy_at(price)
        action = Engine::Action::BuyTrain.new(entity, train: train, price: price, variant: train.name)
        game.process_action(action, add_auto_actions: true)
      end

      it 'accepts half the list price' do
        expect(buy_at(train.price / 2).exception).to be_nil
      end

      it 'refuses the list price' do
        expect(buy_at(train.price).exception.message).to start_with('Cannot buy a')
      end
    end

    context 'with an 18USA company that sells trains during the track step' do
      let(:game) { Engine::Game.load(fixture_data('18USA/18USA_game_end_bankrupt'), at_action: 300) }
      let(:entity) { game.current_entity }
      let(:train) { game.depot.depot_trains.first }
      let(:company) { game.companies.find { |c| !c.closed? } }

      before do
        company.owner = entity
        entity.companies << company
        company.add_ability(train_discount(when: 'owning_corp_or_turn'))
      end

      def buy_at(price)
        action = Engine::Action::BuyTrain.new(company, train: train, price: price, variant: train.name)
        game.process_action(action, add_auto_actions: true)
      end

      it 'accepts the discounted price' do
        expect(game.round.active_step).not_to respond_to(:buyable_trains)
        expect(buy_at(90).exception).to be_nil
        expect(entity.trains).to include(train)
      end

      it 'refuses the list price' do
        expect(buy_at(100).exception.message).to eq('Cannot buy a 2 train for $100')
      end
    end

    describe '#depot_train_price' do
      let(:game) { Engine::Game.load(fixture_data('1889/314'), at_action: 23) }
      let(:train) { game.depot.depot_trains.first }

      it 'applies the discount of a corporation' do
        game.current_entity.add_ability(train_discount)

        expect(game.depot_train_price(game.current_entity, train, 80)).to eq(72)
      end

      it 'ignores a corporation discount with a limited number of uses' do
        game.current_entity.add_ability(train_discount(count: 1))

        expect(game.depot_train_price(game.current_entity, train, 80)).to eq(80)
      end
    end

    it 'loads a game with an old train purchase at another price' do
      data = fixture_data('1889/314')
      data['actions'].find { |a| a['id'] == 24 }['price'] = 70
      game = Engine::Game.load(data, at_action: 24)

      expect(game.exception).to be_nil
      expect(game.last_game_action_id).to eq(24)
    end
  end
end
