# frozen_string_literal: true

require 'spec_helper'

require 'json'

module Engine
  describe Game::G1856::Game do
    def fixture_data(name)
      @fixture_data ||= {}
      @fixture_data[name] ||= JSON.parse(File.read(File.join(FIXTURES_DIR, '1856', "#{name}.json")))
    end

    def load_fixture(name, at_action)
      Engine::Game.load(fixture_data(name), at_action: at_action).maybe_raise!
    end

    def action_from_fixture(name, id)
      JSON.parse(JSON.generate(fixture_data(name)['actions'].find { |a| a['id'] == id }))
    end

    def process(game, action)
      game.process_action(action, validate_auto_actions: true).maybe_raise!
    end

    def process_auto(game, action)
      game.process_action(action, add_auto_actions: true).maybe_raise!
    end

    def messages_for(game, action_id)
      game.log.select { |e| e.action_id == action_id }.map { |e| e.message.strip }
    end

    def expect_reload_matches(data, game)
      reloaded = Engine::Game.load(
        data.merge('actions' => JSON.parse(JSON.generate(game.raw_actions)))
      ).maybe_raise!

      expect(reloaded.log.to_a.map { |e| [e.action_id, e.message] })
        .to eq(game.log.to_a.map { |e| [e.action_id, e.message] })
      expect(reloaded.round.active_step&.class).to eq(game.round.active_step&.class)
      expect(reloaded.round.paid_interest.keys.map(&:name).sort)
        .to eq(game.round.paid_interest.keys.map(&:name).sort)
      expect(reloaded.corporations.to_h { |c| [c.name, [c.cash, c.loans.size, c.trains.map(&:name)]] })
        .to eq(game.corporations.to_h { |c| [c.name, [c.cash, c.loans.size, c.trains.map(&:name)]] })
      expect(reloaded.players.to_h { |p| [p.name, p.cash] })
        .to eq(game.players.to_h { |p| [p.name, p.cash] })
      reloaded
    end

    context '1856 loan interest timing' do
      let(:data_89363) { fixture_data('89363') }
      let(:data_end_bank) { fixture_data('1856_game_end_bank') }
      let(:data_hotseat001) { fixture_data('hotseat001') }

      it 'pays interest before buying a train when a corporation with no train skips its route' do
        game = load_fixture('89363', 34)
        process(game, action_from_fixture('89363', 35))
        process(game, action_from_fixture('89363', 36))

        lps = game.corporation_by_id('LPS')
        logs = messages_for(game, 36)
        expect(logs.index('LPS pays $10 interest')).to be < logs.index('LPS does not run')
        expect(logs.index('LPS pays $10 interest'))
          .to be < logs.index("LPS's share price moves left from $65 to $60")
        expect(lps.cash).to eq(415)
        expect(lps.loans.size).to eq(1)
        expect(game.round.paid_interest[lps]).to be(true)
        expect(game.round.active_step).to be_a(Game::G1856::Step::BuyTrain)
        expect_reload_matches(data_89363, game)

        process(game, action_from_fixture('89363', 37))
        expect(messages_for(game, 37)).not_to include(a_string_matching(/interest/))
        expect(lps.cash).to eq(315)
        expect(lps.trains.map(&:name)).to eq(['2'])
        expect_reload_matches(data_89363, game)
      end

      it 'pays interest before buying a train when a corporation with trains has no legal route' do
        game = load_fixture('89363', 71)
        process(game, action_from_fixture('89363', 72))
        process(game, action_from_fixture('89363', 73))

        ca = game.corporation_by_id('CA')
        logs = messages_for(game, 73)
        expect(logs.index('CA pays $20 interest')).to be < logs.index('CA does not run')
        expect(logs.index('CA pays $20 interest'))
          .to be < logs.index("CA's share price moves left from $60 to $55")
        expect(ca.cash).to eq(265)
        expect(ca.loans.size).to eq(2)
        expect(ca.trains.map(&:name)).to eq(['2'])
        expect(game.round.paid_interest[ca]).to be(true)
        expect_reload_matches(data_89363, game)

        buy_train = {
          'type' => 'buy_train',
          'entity' => 'CA',
          'entity_type' => 'corporation',
          'id' => 74,
          'train' => '2-5',
          'price' => 100,
          'variant' => '2',
        }
        process(game, buy_train)
        expect(messages_for(game, 74)).not_to include(a_string_matching(/interest/))
        expect(ca.cash).to eq(165)
        expect(ca.trains.map(&:name)).to eq(%w[2 2])
        expect_reload_matches(data_89363, game)
      end

      it 'still pays interest after running routes and before dividends' do
        game = load_fixture('89363', 65)
        process(game, action_from_fixture('89363', 66))
        process(game, action_from_fixture('89363', 67))
        process(game, action_from_fixture('89363', 68))

        lps = game.corporation_by_id('LPS')
        logs = messages_for(game, 68)
        expect(logs.index('LPS runs a 2 train for $50: C14-B13'))
          .to be < logs.index('LPS pays $20 interest')
        expect(lps.cash).to eq(395)
        expect(game.round.paid_interest[lps]).to be(true)
        expect(game.round.active_step).to be_a(Game::G1856::Step::Dividend)
        expect_reload_matches(data_89363, game)

        process(game, action_from_fixture('89363', 69))
        expect(messages_for(game, 69)).not_to include(a_string_matching(/interest/))
        expect_reload_matches(data_89363, game)
      end

      it 'pays interest even when the corporation skips buying trains after its route is skipped' do
        game = load_fixture('1856_game_end_bank', 558)
        process(game, action_from_fixture('1856_game_end_bank', 559))
        process(game, action_from_fixture('1856_game_end_bank', 560))
        process(game, action_from_fixture('1856_game_end_bank', 561))

        thb = game.corporation_by_id('THB')
        logs = messages_for(game, 561)
        expect(logs.index('THB pays $20 interest')).to be < logs.index('THB does not run')
        expect(logs.index('THB pays $20 interest'))
          .to be < logs.index("THB's share price moves left from $90 to $80")
        expect(logs.index('THB pays $20 interest'))
          .to be < logs.index('THB automatically skips buy trains because it has no room for more trains')
        expect(thb.cash).to eq(41)
        expect(thb.loans.size).to eq(2)
        expect(game.round.paid_interest[thb]).to be(true)
        expect_reload_matches(data_end_bank, game)
      end

      it 'pays interest before buying a train when there is nothing else left to do' do
        game = load_fixture('hotseat001', 70)
        process(game, action_from_fixture('hotseat001', 71))

        ca = game.corporation_by_id('CA')
        logs = messages_for(game, 71)
        expect(logs.index('CA pays $10 interest')).to be < logs.index('CA does not run')
        expect(logs.index('CA pays $10 interest'))
          .to be < logs.index("CA's share price moves left from $60 to $55")
        expect(ca.cash).to eq(265)
        expect(game.round.paid_interest[ca]).to be(true)
        expect(game.round.active_step).to be_a(Game::G1856::Step::BuyTrain)
        expect_reload_matches(data_hotseat001, game)

        process(game, action_from_fixture('hotseat001', 72))
        expect(messages_for(game, 72)).not_to include(a_string_matching(/interest/))
        expect(ca.cash).to eq(40)
        expect_reload_matches(data_hotseat001, game)
      end

      it 'charges only $90 for a loan taken after the route step is skipped' do
        game = load_fixture('89363', 39)
        process(game, action_from_fixture('89363', 40))
        ca = game.corporation_by_id('CA')
        expect(messages_for(game, 40)).to include('CA owes no interest')
        expect(game.round.paid_interest[ca]).to be(true)
        expect_reload_matches(data_89363, game)

        process(game, action_from_fixture('89363', 41))
        expect(messages_for(game, 41)).to eq(['CA takes a loan and receives $90'])
        expect(ca.cash).to eq(285)
        expect(ca.loans.size).to eq(1)
        expect_reload_matches(data_89363, game)
      end

      it 'allows the WSRC token after a skipped route' do
        game = load_fixture('89363', 100)
        2.times do
          process_auto(game, { 'type' => 'pass', 'entity' => 'LPS', 'entity_type' => 'corporation' })
        end
        (102..109).each { |id| process(game, action_from_fixture('89363', id)) }

        ca = game.corporation_by_id('CA')
        wsrc = game.company_by_id('WSRC')
        process_auto(game, {
                       'type' => 'buy_company',
                       'entity' => 'CA',
                       'entity_type' => 'corporation',
                       'company' => 'WSRC',
                       'price' => 65,
                     })
        tile = game.tiles.find { |t| t.name == '59' }
        process_auto(game, {
                       'type' => 'lay_tile',
                       'entity' => 'WSRC',
                       'entity_type' => 'company',
                       'hex' => 'I12',
                       'tile' => tile.id,
                       'rotation' => 1,
                     })

        expect(game.round.actions_for(wsrc)).to include('place_token')

        process_auto(game, {
                       'type' => 'place_token',
                       'entity' => 'WSRC',
                       'entity_type' => 'company',
                       'city' => '59-0-0',
                       'slot' => 0,
                       'tokener' => 'CA',
                     })
        expect(game.hex_by_id('I12').tile.cities.flat_map(&:tokens).compact.map(&:corporation)).to include(ca)
        expect(game.log.map(&:message).join("\n")).to include('CA (WSRC) places a token on I12 (Kitchener)')
        expect_reload_matches(data_89363, game)
      end

      it 'does not allow the WSRC token after a later action following a skipped route' do
        game = load_fixture('89363', 100)
        2.times do
          process_auto(game, { 'type' => 'pass', 'entity' => 'LPS', 'entity_type' => 'corporation' })
        end
        (102..109).each { |id| process(game, action_from_fixture('89363', id)) }

        ca = game.corporation_by_id('CA')
        wsrc = game.company_by_id('WSRC')
        process_auto(game, {
                       'type' => 'buy_company',
                       'entity' => 'CA',
                       'entity_type' => 'corporation',
                       'company' => 'WSRC',
                       'price' => 65,
                     })
        tile = game.tiles.find { |t| t.name == '59' }
        process_auto(game, {
                       'type' => 'lay_tile',
                       'entity' => 'WSRC',
                       'entity_type' => 'company',
                       'hex' => 'I12',
                       'tile' => tile.id,
                       'rotation' => 1,
                     })
        ca.set_cash(1000, game.bank)
        train = game.depot.depot_trains.first
        process_auto(game, {
                       'type' => 'buy_train',
                       'entity' => 'CA',
                       'entity_type' => 'corporation',
                       'train' => train.id,
                       'price' => train.price,
                       'variant' => train.name,
                     })

        expect(game.round.actions_for(wsrc)).not_to include('place_token')
      end

      it 'does not allow the WSRC token after routes are run' do
        game = load_fixture('1856_game_end_bank', 376)
        process_auto(game, { 'type' => 'pass', 'entity' => 'CPR', 'entity_type' => 'corporation' })
        process(game, action_from_fixture('1856_game_end_bank', 378))

        cpr = game.corporation_by_id('CPR')
        wsrc = game.company_by_id('WSRC')
        expect(game.round.paid_interest[cpr]).to be(true)
        expect(game.round.actions_for(wsrc)).not_to include('place_token')
        expect do
          process_auto(game, {
                         'type' => 'place_token',
                         'entity' => 'WSRC',
                         'entity_type' => 'company',
                         'city' => '59-0-0',
                         'slot' => 0,
                         'tokener' => 'CPR',
                       })
        end.to raise_error(GameError)
      end

      it 'has the president pay interest that a skipped route cannot pay from treasury' do
        game = load_fixture('1856_game_end_bank', 231)
        ca = game.corporation_by_id('CA')
        owner = ca.owner
        expect(ca.cash).to eq(0)
        expect(owner.cash).to eq(54)

        process_auto(game, { 'type' => 'pass', 'entity' => 'CA', 'entity_type' => 'corporation' })

        logs = messages_for(game, game.actions.last.id)
        expect(logs).to include(
          'CA owes $10 interest for 1 loans',
          'CA still owes $10 interest',
          'CA cannot afford remaining $10 interest and president must cover the difference'
        )
        expect(ca.cash).to eq(0)
        expect(owner.cash).to eq(44)
        expect(owner.cash).not_to be_negative
        expect(game.round.paid_interest[ca]).to be(true)
        expect_reload_matches(data_end_bank, game)
      end

      it 'stops at an interest cash crisis when the corporation has not yet acted' do
        game = load_fixture('1856_game_end_bank', 231)
        ca = game.corporation_by_id('CA')
        ca.owner.set_cash(0, game.bank)
        game.round.cash_crisis_player = nil
        game.round.steps.take_while { |s| !s.is_a?(Engine::Step::Route) }.each(&:pass!)
        share_price = ca.share_price.price

        game.round.skip_steps
        game.round.clear_cache!

        expect(game.round.active_step).to be_a(Game::G1856::Step::CashCrisis)
        expect(ca.share_price.price).to eq(share_price)
      end

      it 'sends the president bankrupt when interest at a skipped route cannot be paid' do
        game = load_fixture('1856_game_end_bank', 231)
        ca = game.corporation_by_id('CA')
        owner = ca.owner
        owner.set_cash(0, game.bank)

        process_auto(game, { 'type' => 'pass', 'entity' => 'CA', 'entity_type' => 'corporation' })

        logs = messages_for(game, game.actions.last.id)
        expect(logs).to include(
          'CA owes $10 interest for 1 loans',
          'CA cannot afford remaining $10 interest and president must cover the difference'
        )
        expect(logs).not_to include('CA does not run')
        expect(owner.cash).to be_negative
        expect(game.round.paid_interest[ca]).to be(true)
        expect(game.round.active_step).to be_a(Game::G1856::Step::CashCrisis)

        log_size = game.log.size
        share_price = ca.share_price.price
        process_auto(game, { 'type' => 'bankrupt', 'entity' => 'CA', 'entity_type' => 'corporation' })
        expect(game.log.to_a.drop(log_size).map(&:message)).not_to include('CA does not run', 'CA skips buy trains')
        expect(ca.share_price.price).to be >= share_price - 5
        expect(owner.bankrupt).to be(true)
        expect(game.bankrupted).to be(true)
        expect(game.finished).to be(true)
        expect(game.game_end_reason).to eq(:bankrupt)
      end
    end
  end
end
