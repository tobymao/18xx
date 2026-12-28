# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18PA::Game do
    let(:game) { described_class.new(%w[A B C], id: 1) }
    let(:corporation) { game.corporation_by_id('PRR') }
    let(:scranton) { game.hex_by_id('G12') }
    let(:round) { game.operating_round(1) }
    let(:mining_step) { round.steps.grep(Game::G18PA::Step::BuyMiningToken).first }
    let(:route_step) { round.steps.find { |step| step.is_a?(Game::G18PA::Step::Route) } }

    def connect(corp)
      allow(game.graph).to receive(:reachable_hexes).with(corp).and_return({ scranton => true })
    end

    def scranton_route(train, revenue)
      instance_double(Route, corporation: corporation, train: instance_double(Train, name: train),
                             visited_stops: scranton.tile.towns, revenue: revenue)
    end

    it 'requires access and treasury cash, and sells at most two permanent markers' do
      game.bank.spend(40, corporation)
      expect(game.can_buy_scranton_marker?(corporation)).to be(false)
      connect(corporation)
      expect { game.buy_scranton_marker(corporation) }.to change(corporation, :cash).by(-40)
      expect(game).to be_scranton_marker(corporation)
      expect(game.can_buy_scranton_marker?(corporation)).to be(false)

      other = game.corporation_by_id('CNJ')
      connect(other)
      expect(game.can_buy_scranton_marker?(other)).to be(false)
      game.bank.spend(40, other)
      game.buy_scranton_marker(other)

      expect(game).not_to be_scranton_marker_available
    end

    it 'previews the bonus once per operating turn and excludes 3D routes' do
      game.bank.spend(40, corporation)
      connect(corporation)
      game.buy_scranton_marker(corporation)
      regular = scranton_route('3', 50)
      diesel = scranton_route('3D', 90)

      expect(game.submit_revenue_str([regular, regular, diesel], false)).to eq('$230 ($190 routes + $40 Scranton)')
      expect(game.submit_revenue_str([diesel], false)).to eq('$90')
    end

    it 'checks connectivity only when generating auto actions, not when listing actions' do
      game.bank.spend(40, corporation)
      allow(mining_step).to receive(:current_entity).and_return(corporation)
      allow(game.graph).to receive(:reachable_hexes).with(corporation).and_return({})

      expect(mining_step.actions(corporation)).to eq(%w[choose pass])
      expect(game.graph).not_to have_received(:reachable_hexes)
      passes = mining_step.auto_actions(corporation)
      expect(passes.map(&:type)).to eq(['pass'])
      expect(passes.first.entity).to eq(corporation)

      connect(corporation)
      expect(mining_step.auto_actions(corporation)).to be_nil
    end

    it 'rejects a disconnected purchase in live play but replays a recorded purchase without a graph walk' do
      game.bank.spend(40, corporation)
      action = Action::Choose.new(corporation, choice: 'buy')
      expect { mining_step.process_choose(action) }.to raise_error(GameError, 'Cannot buy a Scranton mining rights token')

      allow(game).to receive(:loading).and_return(true)
      expect(game.graph).not_to receive(:reachable_hexes)
      expect { mining_step.process_choose(action) }.to change(corporation, :cash).by(-40)
      expect(game).to be_scranton_marker(corporation)
      expect(mining_step).to be_passed
    end

    it 'suppresses skip messages for minors and when both mining rights are sold' do
      expect { mining_step.log_skip(game.minors.first) }.not_to(change { game.log.size })
      expect { mining_step.log_skip(corporation) }.to change { game.log.size }.by(1)

      [corporation, game.corporation_by_id('CNJ')].each do |buyer|
        game.bank.spend(40, buyer)
        connect(buyer)
        game.buy_scranton_marker(buyer)
      end

      expect { mining_step.log_skip(corporation) }.not_to(change { game.log.size })
    end

    it 'rejects a submitted bonus that does not match the routes' do
      action = Action::RunRoutes.new(corporation, routes: [], extra_revenue: 40)
      expect { route_step.process_run_routes(action) }.to raise_error(GameError, 'Incorrect Scranton mining rights bonus')
      expect(round.extra_revenue).to eq(0)
      expect(route_step).not_to be_passed
    end

    it 'accepts and records the correct bonus when the route step runs' do
      game.bank.spend(40, corporation)
      connect(corporation)
      game.buy_scranton_marker(corporation)
      train = instance_double(Train, name: '3', owner: corporation, operated: false)
      route = instance_double(Route, train: train, visited_stops: scranton.tile.towns,
                                     revenue: 50, revenue_str: 'Scranton', abilities: nil)

      missing = Action::RunRoutes.new(corporation, routes: [route])
      expect { route_step.process_run_routes(missing) }.to raise_error(GameError, 'Incorrect Scranton mining rights bonus')

      correct = Action::RunRoutes.new(corporation, routes: [route], extra_revenue: 40)
      route_step.process_run_routes(correct)
      expect(round.extra_revenue).to eq(40)
      expect(round.routes).to eq([route])
      expect(route_step).to be_passed
    end

    it 'records the submitted bonus during replay without recomputing visited stops' do
      game.bank.spend(40, corporation)
      connect(corporation)
      game.buy_scranton_marker(corporation)
      train = instance_double(Train, name: '3', owner: corporation, operated: false)
      route = instance_double(Route, train: train, revenue: 50, revenue_str: 'Scranton', abilities: nil)
      action = Action::RunRoutes.new(corporation, routes: [route], extra_revenue: 40)
      allow(game).to receive(:loading).and_return(true)
      expect(route).not_to receive(:visited_stops)

      route_step.process_run_routes(action)
      expect(round.extra_revenue).to eq(40)
      expect(round.routes).to eq([route])
      expect(route_step).to be_passed
    end
  end
end
