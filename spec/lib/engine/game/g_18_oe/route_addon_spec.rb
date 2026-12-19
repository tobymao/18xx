# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'
require_relative 'route_helpers'

describe 'G18OE train add-ons after a route run (§15.11, §11.3.4)' do
  include G18OESpecHelpers

  include_context 'with 18OE route helpers'

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:corp) { game.corporation_by_id('DSJ') }
  let(:minor_l) { start_minor!(game, 'L', player, 'RU') }
  let(:round) { enter_round!(game, game.operating_round(1)) }
  let(:step) { round_step(round, Engine::Game::G18OE::Step::Route) }

  it 'keeps the marked train distance for the sea pool check after replaying the run' do
    corp.add_ability(minor_l.abilities.first)
    baltic!
    lay_code!('I52', 'city=revenue:10;path=a:0,b:_0;path=a:3,b:_0')
    token!('I50', corp)
    token!('I52', corp)
    token!('J63', corp)
    fund!(game, corp, 125)
    game.buy_port_authority!(corp, :north_sea)
    train = game.trains.find { |t| t.name == '2+2' && !t.owner.is_a?(Engine::Corporation) }
    game.buy_train(corp, train, :free)
    allow(step).to receive(:current_entity).and_return(corp)
    step.process_choose(Engine::Action::Choose.new(corp, choice: "one_plus_one_marker:#{train.id}"))

    route = Engine::AutoRouter.new(game).path([train], corp).first[train].find do |candidate|
      candidate.visited_stops.map { |stop| stop.hex.id } == %w[I50 J63 K60 H55 B41]
    end
    route.routes = [route]
    revenue = route.revenue
    action = Engine::Action::RunRoutes.new(corp, routes: [route], extra_revenue: 0, subsidy: 0)
    replayed = Engine::Action::RunRoutes.from_h(JSON.parse(JSON.generate(action.to_h)), game)

    step.process_run_routes(replayed)

    expect(train.name).to eq('2+2')
    expect { game.routes_revenue(round.routes) }.not_to raise_error
    expect(game.routes_revenue(round.routes)).to eq(revenue)
  end
end
