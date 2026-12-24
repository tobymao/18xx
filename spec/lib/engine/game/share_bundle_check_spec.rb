# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::Base do
    def fixture_data(fixture)
      JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json"))
    end

    def submit(fixture, action_id, changes = {})
      data = fixture_data(fixture)
      action = data['actions'].find { |a| a['id'] == action_id }.except('auto_actions').merge(changes).compact
      game = Engine::Game.load(data, at_action: action_id - 1)
      game.process_action(action, add_auto_actions: true)
    end

    describe 'new share sales' do
      {
        'a player sells at the market price' => ['1889/314', 55],
        'a corporation issues shares below the market price' => ['1846/3099', 75],
        'a player sells a trainless corporation at half price' => ['1860/1860_game_end_bank', 514],
        'the price per share is not a whole number in 18MT' => ['18MT/18MT_game_end_bankrupt', 385],
        'the price per share is not a whole number in 18CO' => ['18CO/18CO_game_end_bankrupt', 495],
        'the step sets the price' => ['1841/1841_game_end_bank', 248],
      }.each do |description, (fixture, action_id)|
        it "accepts the offered price when #{description}" do
          expect(submit(fixture, action_id).exception).to be_nil
        end
      end

      {
        'a higher price' => ['1889/314', 55, { 'share_price' => 5000 }],
        'a lower price' => ['1889/314', 55, { 'share_price' => 1 }],
        'a price that is not a number' => ['1889/314', 55, { 'share_price' => '5000' }],
        'more than the shares hold' => ['1889/314', 71, { 'percent' => 40 }],
        'a higher price for issued shares' => ['1846/3099', 75, { 'share_price' => 5000 }],
        'the market price for issued shares' => ['1846/3099', 75, { 'share_price' => nil }],
        'the full price for a trainless corporation' => ['1860/1860_game_end_bank', 514, { 'share_price' => nil }],
        'the market price when the step sets a lower one' => ['1841/1841_game_end_bank', 248, { 'share_price' => nil }],
      }.each do |description, (fixture, action_id, changes)|
        it "refuses #{description}" do
          game = submit(fixture, action_id, changes)

          expect(game.exception).to be_a(GameError)
          expect(game.exception.message).to start_with('Cannot sell')
          expect(game.last_game_action_id).to eq(action_id - 1)
        end
      end

      it 'refuses a higher price when the server validates the action' do
        data = fixture_data('1889/314')
        action = data['actions'].find { |a| a['id'] == 55 }.merge('share_price' => 5000)
        game = Engine::Game.load(data, at_action: 54)
        game.process_action(action, validate_auto_actions: true)

        expect(game.exception.message).to eq('Cannot sell 40% of KO for ¥5000 per share')
      end

      context 'with an 18MEX sale that only fits in the market as a swap' do
        let(:game) { Engine::Game.load(fixture_data('18MEX/13315'), at_action: 437) }
        let(:ndm) { game.corporation_by_id('NdM') }
        let(:sale) do
          {
            'type' => 'sell_shares',
            'entity' => 109,
            'entity_type' => 'player',
            'shares' => %w[NdM_2],
            'percent' => 10,
            'swap' => 'NdM_8',
          }
        end

        before do
          allow(game.share_pool).to receive(:fit_in_bank?) { |bundle| bundle.percent <= 5 }
        end

        it 'accepts the market price' do
          expect(game.sellable_bundles(game.player_by_id(109), ndm).map(&:percent)).not_to include(10)

          game.process_action(sale, add_auto_actions: true)

          expect(game.exception).to be_nil
        end

        it 'refuses a higher price' do
          game.process_action(sale.merge('share_price' => 5000), add_auto_actions: true)

          expect(game.exception.message).to start_with('Cannot sell 10% of NdM')
        end
      end
    end

    describe 'new share purchases' do
      it 'accepts whole shares' do
        expect(submit('1889/314', 10).exception).to be_nil
      end

      [1, 5, 20].each do |percent|
        it "refuses a 10% share bought as #{percent}%" do
          game = submit('1889/314', 10, { 'percent' => percent })

          expect(game.exception).to be_a(GameError)
          expect(game.exception.message).to eq("Cannot buy #{percent}% of KO with those shares")
        end
      end

      context "with part of a president's share offered by another player in 1841" do
        let(:purchase) do
          {
            'type' => 'buy_shares',
            'entity' => 605,
            'entity_type' => 'player',
            'shares' => %w[CTDA_1 CTDA_2 CTDA_0],
            'percent' => 30,
            'share_price' => 1,
            'total_price' => 3,
          }
        end
        let(:game) { Engine::Game.load(fixture_data('1841/132002'), at_action: 299) }

        it 'accepts the offered part' do
          game.process_action(purchase, add_auto_actions: true)

          expect(game.exception).to be_nil
          expect(game.player_by_id(605).percent_of(game.corporation_by_id('CTDA'))).to be >= 30
        end

        it 'refuses a part that is not offered' do
          game.process_action(purchase.merge('percent' => 5), add_auto_actions: true)

          expect(game.exception.message).to eq('Cannot buy 5% of CTDA with those shares')
        end
      end
    end

    it 'still loads a game with an old sale at another price' do
      data = fixture_data('1889/314')
      data['actions'] = data['actions'].take_while { |a| a['id'] <= 55 }
      data['actions'].last['share_price'] = 50

      expect(Engine::Game.load(data, strict: true).exception).to be_nil
    end
  end
end
