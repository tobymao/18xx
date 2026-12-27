# frozen_string_literal: true

require 'spec_helper'
require 'view/game/route_selector'

describe View::Game::RouteSelector do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:router) { Engine::AutoRouter.new(game) }
  let(:component) do
    described_class.new(nil, game: game, autorouter: router, autorouter_running: true, routes: [double('route')])
  end

  it 'stops a running auto-router and clears it from the store on cleanup' do
    router.running = true

    component.cleanup

    expect(router.running).to be(false)
    expect(component.store).to include(autorouter: nil, autorouter_running: false, routes: [], selected_route: nil)
  end

  describe 'buttons' do
    let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374) }
    let(:running) { true }
    let(:component) do
      described_class.new(nil, game: game, game_data: { 'mode' => :hotseat }, autorouter: running ? router : nil,
                               autorouter_running: running, routes: [], selected_route: nil)
    end

    before do
      router.running = running
      %i[adjustable_train_list? adjustable_train_sizes?].each do |name|
        game.define_singleton_method(name) { |_entity| false }
      end
      game.define_singleton_method(:reset_adjustable_trains!) { |_entity, _routes| nil }
      allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
      allow(component).to receive(:update)
      allow(component).to receive(:setting_for).and_return(nil)
    end

    def buttons
      found = {}
      collect = lambda do |node|
        next unless node.is_a?(Array)

        if node[0].to_s.start_with?('button') && node[2].is_a?(String)
          found[node[2]] = node[1][:on][:click]
        else
          node.each { |child| collect.call(child) }
        end
      end
      collect.call(component.actions(false))
      found
    end

    ['Clear Train', 'Clear All', 'Reset', 'Stop Auto'].each do |label|
      it "stops a running auto-router when #{label} is clicked" do
        buttons.fetch(label).call

        expect(router.running).to be(false)
        expect(component.store).to include(autorouter: nil, autorouter_running: false)
      end
    end

    context 'when Auto has been clicked' do
      let(:running) { false }
      let(:found_routes) { [double('route', paths: [], revenue: 0)] }

      def click_auto
        callback = nil
        allow_any_instance_of(Engine::AutoRouter).to receive(:compute) { |_router, _corp, **opts| callback = opts[:callback] }
        buttons.fetch('Auto').call
        callback
      end

      it 'shows the routes the auto-router calls back with' do
        click_auto.call(found_routes)

        expect(component.store[:routes]).to equal(found_routes)
      end

      it 'ignores the auto-router once a train is cleared' do
        callback = click_auto
        buttons.fetch('Clear Train').call

        callback.call(found_routes)

        expect(component.store[:routes]).to eq([])
        expect(component.store[:autorouter]).to be_nil
      end
    end
  end

  describe 'auto with autofilled routes' do
    let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374) }
    let(:entity) { game.round.current_entity }
    let(:trains) { game.route_trains(entity).sort_by(&:price) }
    let(:routes) { [] }
    let(:component) do
      described_class.new(nil, game: game, game_data: { 'mode' => :hotseat }, routes: routes, selected_route: nil)
    end

    before do
      %i[adjustable_train_list? adjustable_train_sizes?].each do |name|
        game.define_singleton_method(name) { |_entity| false }
      end
      game.define_singleton_method(:reset_adjustable_trains!) { |_entity, _routes| nil }
      allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
      allow(component).to receive(:update)
      allow(component).to receive(:route_prop).and_return('#A40122')
      allow(component).to receive(:setting_for) do |option, _game = nil|
        Lib::Settings::SETTINGS[option] || Lib::Settings::SETTINGS[option.to_sym]
      end
    end

    def collect_buttons(node, found = {})
      return found unless node.is_a?(Array)

      if node[0].to_s.start_with?('button') && node[2].is_a?(String)
        found[node[2]] = node[1][:on][:click]
      else
        node.each { |child| collect_buttons(child, found) }
      end
      found
    end

    def buttons
      collect_buttons(component.actions(false))
    end

    def click_auto
      captured = nil
      allow_any_instance_of(Engine::AutoRouter).to receive(:compute) do |router, _corp, **opts|
        captured = [router, opts]
      end
      buttons.fetch('Auto').call
      captured
    end

    def last_run_route_for(train, route_list = [])
      operating = entity.operating_history
      last_run = operating[operating.keys.max]
      Engine::Route.new(
        game,
        game.phase,
        train,
        connection_hexes: last_run.routes[train],
        routes: route_list,
        halts: last_run.halts[train],
        nodes: last_run.nodes[train],
      )
    end

    it 'searches again for routes autofilled from the last run' do
      component.generate_last_routes!

      _router, opts = click_auto

      expect(component.store[:autofilled_routes].size).to eq(2)
      expect(opts[:routes]).to be_empty
    end

    it 'keeps a route drawn by the user' do
      route = last_run_route_for(trains.first, routes)
      routes << route

      _router, opts = click_auto

      expect(opts[:routes]).to eq([route])
    end

    it 'keeps an autofilled route after the user changes its halts' do
      component.generate_last_routes!
      route = component.store[:routes].first
      halt_click = collect_buttons(component.halt_actions(route, '0', 'halt')).fetch('halt')

      halt_click.call
      _router, opts = click_auto

      expect(component.store[:autofilled_routes]).not_to include(route)
      expect(opts[:routes]).to eq([route])
    end

    it 'treats routes returned by Auto as prefilled on the next Auto press' do
      component.generate_last_routes!
      captured = click_auto
      route_list = trains.map { |train| last_run_route_for(train) }
      route_list.each { |route| route.routes = route_list }
      router, _opts = captured
      router.running = false
      captured.last[:callback].call(route_list)

      expect(component.store[:routes]).to equal(route_list)
      expect(component.autofilled_route?(route_list.first)).to be(false)

      _next_router, next_opts = click_auto
      expect(next_opts[:routes]).to eq(route_list)
    end

    it 'keeps the previous routes and marks while Auto finds less revenue' do
      component.generate_last_routes!
      previous_routes = component.store[:routes].dup
      low_route = last_run_route_for(trains.first)
      router, opts = click_auto
      router.running = false

      expect(component.auto_revenue([low_route])).to be < component.auto_revenue(previous_routes)

      opts[:callback].call([low_route])
      expect(component.store[:routes]).to eq(previous_routes)
      expect(component.store[:autofilled_routes]).to eq(previous_routes)
      expect(component.store[:selected_route]).to equal(previous_routes.first)

      opts[:callback].call([])
      expect(component.store[:routes]).to eq(previous_routes)
      expect(component.store[:autofilled_routes]).to eq(previous_routes)
    end

    it 'lets a later, better Auto result replace kept routes' do
      component.generate_last_routes!
      previous_routes = component.store[:routes].dup
      low_route = last_run_route_for(trains.first)
      better_route = last_run_route_for(trains.first)
      allow(better_route).to receive(:revenue).and_return(component.auto_revenue(previous_routes) + 1)
      router, opts = click_auto
      router.running = false

      opts[:callback].call([low_route])
      expect(component.store[:routes]).to eq(previous_routes)

      opts[:callback].call([better_route])
      expect(component.store[:routes]).to eq([better_route])
      expect(component.store[:selected_route]).to equal(better_route)
      expect(component.autofilled_route?(better_route)).to be(false)
    end

    it 'does not let an invalid previous route block the Auto result' do
      component.generate_last_routes!
      previous_routes = component.store[:routes].dup
      allow(previous_routes.last).to receive(:revenue).and_raise(Engine::GameError, 'invalid')
      result = [last_run_route_for(trains.first)]
      router, opts = click_auto
      router.running = false

      expect(component.auto_revenue(previous_routes)).to eq(-1)

      opts[:callback].call(result)
      expect(component.store[:routes]).to eq(result)
      expect(component.store[:selected_route]).to equal(result.first)
    end

    it 'keeps a user-drawn route when a last-run route is invalid' do
      component.generate_last_routes!
      user_route, autofilled_route = component.store[:routes]
      component.unmark_autofilled_route(user_route)
      allow(autofilled_route).to receive(:revenue).and_raise(Engine::GameError, 'invalid')
      router, opts = click_auto
      router.running = false

      expect(opts[:routes]).to eq([user_route])

      opts[:callback].call(opts[:routes])
      expect(component.store[:routes]).to eq([user_route])
      expect(component.store[:selected_route]).to equal(user_route)
    end

    it 'keeps the previous routes and marking when the path walk fails' do
      component.generate_last_routes!
      user_route, autofilled_route = component.store[:routes]
      component.unmark_autofilled_route(user_route)
      router, opts = click_auto
      router.running = false

      opts[:callback].call(opts[:routes])

      expect(component.store[:routes]).to eq([user_route, autofilled_route])
      expect(component.store[:selected_route]).to equal(user_route)
      expect(component.store[:autofilled_routes]).to eq([autofilled_route])
    end

    it 'replaces the marks when autofilling again after Reset' do
      component.generate_last_routes!
      old_routes = component.store[:routes].dup
      component.store(:selected_route, old_routes.first, skip: true)
      buttons.fetch('Clear All').call
      expect(component.store[:routes]).to eq(old_routes)

      buttons.fetch('Reset').call
      expect(component.store[:routes]).to be_empty

      new_routes = component.generate_last_routes!

      expect(component.store[:autofilled_routes]).to eq(new_routes)
      expect(component.store[:autofilled_routes]).not_to include(*old_routes)
    end

    it 'unmarks an autofilled route after changing its size' do
      game.define_singleton_method(:adjustable_train_sizes?) { |_entity| true }
      game.define_singleton_method(:increase_route_train) { |_entity, _route| nil }
      game.define_singleton_method(:decrease_route_train) { |_entity, _route| nil }
      component.generate_last_routes!
      route = component.store[:routes].first
      component.store(:selected_route, route, skip: true)

      ['+Size', '-Size'].each do |label|
        component.store(:autofilled_routes, component.store[:routes], skip: true)
        buttons.fetch(label).call
        expect(component.store[:autofilled_routes]).not_to include(route)
      end
    end

    it 'clears stale marking when rendering after the corporation changes' do
      component.generate_last_routes!
      old_routes = component.store[:routes].dup
      component.store(:last_entity, game.corporations.find { |corp| corp != entity }, skip: true)

      component.render

      expect(component.store[:routes]).not_to include(*old_routes)
      expect(component.store[:autofilled_routes]).not_to include(*old_routes)
      expect(component.store[:autofilled_routes]).to match_array(component.store[:routes])
    end
  end
end
