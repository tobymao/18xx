# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

require 'find'
require 'json'
require 'timeout'

module Engine
  describe Game::G18EU::Game do
    it 'logs a bid before the players who drop out and the win' do
      game = described_class.new(%w[a b c])
      first, second = game.players
      minor = game.minor_by_id('1')
      game.process_action(Engine::Action::Bid.new(first, minor: minor, price: 100)).maybe_raise!
      game.process_action(Engine::Action::Bid.new(second, minor: minor, price: second.cash)).maybe_raise!

      messages = game.log.map(&:message)
      expect(messages[messages.index("b bids £450 for #{minor.name}"), 4]).to eq(
        [
          "b bids £450 for #{minor.name}",
          "a cannot bid £455 and is out of the auction for #{minor.name}",
          "c cannot bid £455 and is out of the auction for #{minor.name}",
          "b wins the auction for #{minor.name} with a bid of £450",
        ]
      )
    end

    let(:players) { %w[a b c] }

    let(:actions) do
      [
        { 'type' => 'bid', 'entity' => 'a', 'entity_type' => 'player', 'minor' => '1', 'price' => 100, 'id' => 1 },
        { 'type' => 'pass', 'entity' => 'b', 'entity_type' => 'player', 'id' => 2 },
        { 'type' => 'bid', 'entity' => 'c', 'entity_type' => 'player', 'minor' => '1', 'price' => 410, 'id' => 3 },
        { 'type' => 'pass', 'entity' => 'a', 'entity_type' => 'player', 'id' => 4 },
        {
          'type' => 'program_auction_bid',
          'entity' => 'c',
          'entity_type' => 'player',
          'id' => 5,
          'bid_target' => '15',
          'enable_maximum_bid' => false,
          'maximum_bid' => '100',
          'enable_buy_price' => true,
          'buy_price' => '60',
          'auto_pass_after' => false,
        },
        { 'type' => 'bid', 'entity' => 'b', 'entity_type' => 'player', 'minor' => '2', 'price' => 100, 'id' => 6 },
      ]
    end

    # issue 9615
    # with the right combination of auto actions and player order, the auto actions could enter an infinite loop
    # of continuous Pass actions.  This test creates those conditions, attempting to trigger the loop,
    # but protected by a timeout.

    context '18EU programmed actions loop setup' do
      let(:players) { %w[a b c] }
      subject(:subject_with_actions) { Game::G18EU::Game.new(players, actions: actions) }

      it 'should not enter infinite loop' do
        expect(subject_with_actions.raw_actions.size).to be 6
        expect(subject_with_actions.current_entity.name).to be players[0]
        expect(subject.players.map(&:cash)).to eq([450, 450, 40])

        Timeout.timeout(10) do
          # Do not allow longer than 10 seconds to process pass action
          action = Engine::Action::Pass.new(subject_with_actions.current_entity)
          subject_with_actions.process_action(action, add_auto_actions: true)

          expect(subject_with_actions.raw_actions.size).to be 7
          expect(subject_with_actions.current_entity.name).to be players[2]
          expect(subject.players.map(&:cash)).to eq([450, 350, 40])
        end
      end
    end

    # issue 10222
    # prevent the purchase of stock over 60% in the stock round, can only obtain that through mergers.

    context '18EU cant buy stock while at limit 10222' do
      describe 'prohibit_buy_over_60' do
        it 'should not allow stock purchase' do
          game = fixture_at_action(488)

          action = Engine::Action::BuyShares.new(game.current_entity, shares: game.corporation_by_id('RPR').available_share,
                                                                      percent: 10)

          expect(game.exception).to be_nil
          expect(game.current_entity.shares.length).to be 6

          # Prevent player from attempting to purchase > 60% through normal stock buy.
          expect(game.process_action(action).exception).to be_a(GameError)
          expect(game.current_entity.shares.length).to be 6
        end
      end
    end

    describe '74045' do
      let(:game) { fixture_at_action(466) }
      let(:corporation) { game.current_entity }
      let(:trains) { game.route_trains(corporation) }
      let(:pullman) { trains.find { |train| game.pullman?(train) } }
      let(:three_train) { trains.find { |train| train.name == '3' } }
      let(:router) { AutoRouter.new(game) }
      let(:candidates) { router.path(trains, corporation).first }

      def stop_ids(routes)
        routes.map { |route| route.hexes.first.id }
      end

      it 'offers the auto-router a Pullman route (issue 7660) for every connected city and off-board' do
        expect(corporation.name).to eq('BNR')
        expect(stop_ids(candidates[pullman])).to contain_exactly('A10', 'B17', 'B19', 'D13')
      end

      it 'lets the Pullman run only to a stop on another route' do
        best = candidates[three_train].first
        end_stop, middle_stop, off_route = %w[A10 B17 D13].map do |hex_id|
          candidates[pullman].find { |route| route.hexes.first.id == hex_id }
        end

        expect(router.real_revenue([best, end_stop])).to eq(210)
        expect(router.real_revenue([best, middle_stop])).to eq(180)
        expect(router.real_revenue([best, off_route])).to eq(-1)
        expect(router.real_revenue([end_stop])).to eq(-1)
        expect { end_stop.revenue }.to raise_error(GameError, 'Pullman cannot be run alone')
      end

      it 'offers every Pullman stop when the other train already has a route using all the track there' do
        prefilled = candidates[three_train].find { |route| route.hexes.map(&:id) == %w[B13 D15 C16 B17 B19 B21] }
        routes = router.path(trains, corporation, routes: [prefilled]).first

        expect(routes[three_train]).to eq([prefilled])
        expect(stop_ids(routes[pullman])).to include('B17', 'B19')
      end
    end

    context '74045' do
      it 'ignores neutral tokens when finding corporations connected to a minor' do
        game = fixture_at_action(520, clear_cache: true)
        game.corporations.each { |corporation| corporation.tokens.each(&:remove!) }

        round = game.round
        player = game.current_entity
        minor = game.minors.find { |m| m.owner == player && !m.closed? }
        ability = game.abilities(minor, :exchange)

        expect(game.exchange_corporations(ability)).to be_empty
        expect(round.active_step.can_discard?(minor)).to be true
        expect(round.actions_for(player)).to include('choose')

        game.process_action(Engine::Action::Choose.new(player, choice: minor.id))

        expect(game.exception).to be_nil
        expect(minor).to be_closed
      end

      it 'lets a player discard an unconnected minor before exchanging connected minors' do
        game = fixture_at_action(502, clear_cache: true)
        round = game.round
        player = game.current_entity
        minor = game.minor_by_id('13')

        expect(round.actions_for(player)).to include('choose')
        expect(round.actions_for(player)).not_to include('pass')
        expect(round.active_step.choices.keys).to contain_exactly('13')

        game.process_action(Engine::Action::Choose.new(player, choice: minor.id))

        expect(game.exception).to be_nil
        expect(minor).to be_closed
        expect(game.minors.select { |m| m.owner == player && !m.closed? }.map(&:name)).to contain_exactly('3', '14')
        expect(round.current_entity).not_to eq(player)
      end

      it 'only lets the current player exchange or discard a minor' do
        game = fixture_at_action(502, clear_cache: true)
        round = game.round
        other_minor = game.minors.find { |m| m.owner != game.current_entity && !m.closed? }

        expect(round.actions_for(game.current_entity)).to include('choose', 'buy_shares')
        expect(round.actions_for(game.minor_by_id('3'))).to include('buy_shares')
        expect(round.actions_for(other_minor)).not_to include('buy_shares')
        expect(round.actions_for(other_minor.owner)).not_to include('choose', 'buy_shares')
      end

      it 'ends the turn after exchanging a minor for a Market share' do
        game = fixture_at_action(508, clear_cache: true)
        player = game.current_entity
        minor = game.minor_by_id('9')
        corporation = game.corporation_by_id('RPR')
        game.share_pool.transfer_shares(corporation.treasury_shares.first.to_bundle, game.share_pool)

        market_share = game.share_pool.shares_of(corporation).first
        game.process_action(Engine::Action::BuyShares.new(minor, shares: market_share, percent: 10))

        expect(game.exception).to be_nil
        expect(minor).to be_closed
        expect(game.owns_any_minor?(player)).to be_truthy
        expect(game.current_entity).not_to eq(player)
      end

      it 'discards only the chosen minor' do
        game = fixture_at_action(502, clear_cache: true)
        game.corporations.each { |corporation| corporation.tokens.each(&:remove!) }
        round = game.round
        player = game.current_entity
        minor = game.minor_by_id('13')

        expect(round.active_step.choices.keys).to contain_exactly('3', '13', '14')

        game.process_action(Engine::Action::Choose.new(player, choice: minor.id))

        expect(game.exception).to be_nil
        expect(minor).to be_closed
        expect(game.minors.select { |m| m.owner == player && !m.closed? }.map(&:name)).to contain_exactly('3', '14')
      end

      it 'starts the minor final exchange with the priority player when an earlier player is bankrupt' do
        game = fixture_at_action(499, clear_cache: true)
        priority = game.minor_exchange_priority
        game.declare_bankrupt(game.players.first)
        game.process_action(Engine::Action::Pass.new(game.current_entity))

        round = game.round
        expect(game.exception).to be_nil
        expect(round).to be_a(Engine::Game::G18EU::Round::FinalExchange)
        expect(game.current_entity).to eq(priority)
        expect(round.entity_index).to eq(round.entities.index(priority))
      end

      it 'starts the minor final exchange with the next non-bankrupt player when the priority player is bankrupt' do
        game = fixture_at_action(499, clear_cache: true)
        priority = game.minor_exchange_priority
        game.declare_bankrupt(priority)
        game.process_action(Engine::Action::Pass.new(game.current_entity))

        round = game.round
        expect(game.exception).to be_nil
        expect(round).to be_a(Engine::Game::G18EU::Round::FinalExchange)
        expect(priority).to eq(game.players.last)
        expect(game.current_entity).to eq(game.players.first)
      end
    end
  end
end
