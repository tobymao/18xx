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
      oversized_issue = {
        'shares' => %w[B&O_3 B&O_4 B&O_5 B&O_6 B&O_7],
        'percent' => 50,
        'share_price' => nil,
      }

      {
        'a player sells at the market price' => ['1889/314', 55],
        'a corporation issues shares below the market price' => ['1846/3099', 75],
        'a player sells a trainless corporation at half price' => ['1860/1860_game_end_stock_market', 48],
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
        'more issued shares than offered' => ['1846/3099', 75, oversized_issue],
        'more issued shares than offered with a swap' => ['1846/3099', 75, oversized_issue.merge('swap' => 'B&O_1')],
        'shares of another owner' => ['1846/3099', 75, { 'shares' => %w[B&O_1], 'percent' => 10 }],
        "a swap for the president's share of another player" => ['1889/314', 55, { 'swap' => 'KO_0' }],
        'a swap for a share of another corporation' => ['1889/314', 55, { 'swap' => 'SR_1' }],
        'the full price for a trainless corporation' => ['1860/1860_game_end_stock_market', 48, { 'share_price' => nil }],
        'the market price when the step sets a lower one' => ['1841/1841_game_end_bank', 248, { 'share_price' => nil }],
      }.each do |description, (fixture, action_id, changes)|
        it "refuses #{description}" do
          game = submit(fixture, action_id, changes)

          expect(game.exception).to be_a(GameError)
          expect(game.exception.message).to start_with('Cannot sell')
          expect(game.last_game_action_id).to eq(action_id - 1)
        end
      end

      it "refuses another corporation's share at the price of an issued share" do
        data = fixture_data('1846/3099')
        game = Engine::Game.load(data, at_action: 74)
        game.share_by_id('PRR_1').transfer(game.corporation_by_id('B&O'))
        action = data['actions'].find { |a| a['id'] == 75 }.merge('shares' => %w[PRR_1], 'percent' => 10)
        game.process_action(action, add_auto_actions: true)

        expect(game.exception.message).to eq('Cannot sell 10% of PRR for $50 per share')
      end

      it 'refuses the same share sold more than once' do
        game = submit('1889/314', 55, { 'shares' => %w[KO_2 KO_2 KO_2 KO_2] })

        expect(game.exception.message).to eq('Cannot trade the same share of KO more than once')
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

    describe 'new sales by a corporation that can also issue shares in 21Moon' do
      let(:game) { Engine::Game.load(fixture_data('21Moon/21Moon_game_end_bankrupt'), at_action: 228) }
      let(:sale) do
        { 'type' => 'sell_shares', 'entity' => 'SSF', 'entity_type' => 'corporation', 'shares' => %w[KR_4], 'percent' => 10 }
      end

      it "accepts another corporation's share at its own price" do
        game.process_action(sale, add_auto_actions: true)

        expect(game.exception).to be_nil
      end

      it "refuses another corporation's share at the price of an issued share" do
        game.process_action(sale.merge('share_price' => 60), add_auto_actions: true)

        expect(game.exception.message).to eq('Cannot sell 10% of KR for ₡60 per share')
      end
    end

    describe 'new sales of a double share in 18CO' do
      let(:data) do
        data = fixture_data('18CO/22032')
        data['settings']['optional_rules'] = %w[pay_per_trash]
        data
      end
      let(:game) { Engine::Game.load(data, at_action: 569) }
      let(:player) { game.player_by_id(2275) }
      let(:dsng) { game.corporation_by_id('DSNG') }
      let(:swap) do
        {
          'type' => 'sell_shares',
          'entity' => 2275,
          'entity_type' => 'player',
          'shares' => %w[DSNG_2],
          'percent' => 20,
          'swap' => 'DSNG_6',
        }
      end

      it 'accepts an offered swap' do
        game.process_action(swap, add_auto_actions: true)

        expect(game.exception).to be_nil
        expect(player.shares_of(dsng).map(&:id)).to include('DSNG_6')
      end

      it 'accepts an offered swap when selling without one has a reduced price' do
        allow(dsng).to receive(:operated?).and_return(false)
        expect(game.sellable_bundles(player, dsng).find { |b| b.percent == 20 }.price_per_share).to be < dsng.share_price.price

        game.process_action(swap, add_auto_actions: true)

        expect(game.exception).to be_nil
      end

      it 'refuses a swap for a share that is not in the market' do
        game.process_action(swap.merge('swap' => 'DSNG_4'), add_auto_actions: true)

        expect(game.exception.message).to start_with('Cannot sell 20% of DSNG')
      end

      it 'refuses a single share sold as a double share' do
        game.share_by_id('DSNG_4').transfer(player)
        game.process_action(swap.except('swap').merge('shares' => %w[DSNG_4]), add_auto_actions: true)

        expect(game.exception.message).to start_with('Cannot sell 20% of DSNG')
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

      it 'refuses the same share bought more than once' do
        game = submit('1889/314', 10, { 'shares' => %w[KO_1 KO_1], 'percent' => 20 })

        expect(game.exception.message).to eq('Cannot trade the same share of KO more than once')
      end

      it "refuses a swap for another player's share when none is offered" do
        game = submit('1889/314', 11, { 'swap' => 'KO_1' })

        expect(game.exception).to be_a(GameError)
        expect(game.exception.message).to eq('Cannot buy 10% of KO with a swap of 10% of KO')
      end

      context 'with a 10% NdM share in the market in 18MEX' do
        let(:game) { Engine::Game.load(fixture_data('18MEX/13315'), at_action: 437) }
        let(:player) { game.player_by_id(109) }
        let(:ndm) { game.corporation_by_id('NdM') }
        let(:purchase) do
          {
            'type' => 'buy_shares',
            'entity' => 109,
            'entity_type' => 'player',
            'shares' => %w[NdM_2],
            'percent' => 10,
            'swap' => 'NdM_7',
          }
        end

        before { game.share_by_id('NdM_2').transfer(game.share_pool) }

        it "accepts the offered swap of the player's 5% share" do
          expect { game.process_action(purchase, add_auto_actions: true) }.to change(player, :cash).by(-50)

          expect(game.exception).to be_nil
          expect(player.shares_of(ndm).map(&:id)).to contain_exactly('NdM_5', 'NdM_2')
        end

        {
          "the player's 10% share" => 'NdM_5',
          'a 5% share in the market' => 'NdM_8',
        }.each do |description, swap|
          it "refuses a swap of #{description}" do
            game.process_action(purchase.merge('swap' => swap), add_auto_actions: true)

            expect(game.exception.message).to start_with('Cannot buy 10% of NdM with a swap of')
          end
        end

        it 'refuses the offered swap when buying two shares' do
          game.share_by_id('NdM_9').transfer(game.share_pool)
          game.process_action(purchase.merge('shares' => %w[NdM_2 NdM_9], 'percent' => 20), add_auto_actions: true)

          expect(game.exception.message).to start_with('Cannot buy 20% of NdM with a swap of')
        end

        it 'refuses the offered swap when buying for another player' do
          other = game.player_by_id(3542)
          for_other = purchase.merge('purchase_for' => other.id, 'purchase_for_type' => 'player')

          expect { game.process_action(for_other, add_auto_actions: true) }.not_to change(other, :cash)
          expect(game.exception.message).to eq('Cannot buy 10% of NdM with a swap of 5% of NdM')
        end
      end

      it 'refuses a swap while a corporation is buying trains in 18MEX' do
        game = Engine::Game.load(fixture_data('18MEX/13315'), at_action: 492)
        game.share_by_id('NdM_2').transfer(game.share_pool)
        ndm = game.corporation_by_id('NdM')
        player = game.players.find { |p| p.shares_of(ndm).any? { |s| s.percent == 5 } }
        swap = player.shares_of(ndm).find { |s| s.percent == 5 }
        purchase = {
          'type' => 'buy_shares',
          'entity' => player.id,
          'entity_type' => 'player',
          'shares' => %w[NdM_2],
          'percent' => 10,
          'swap' => swap.id,
        }
        game.process_action(purchase, add_auto_actions: true)

        expect(game.exception).to be_a(GameError)
        expect(game.exception.message).to eq('Cannot buy 10% of NdM with a swap of 5% of NdM')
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
