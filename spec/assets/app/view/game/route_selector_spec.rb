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
      let(:found_routes) { [double('route', paths: [])] }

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

      expect(component.store[:autofilled_routes]).to be_empty
      expect(component.store[:routes]).to eq(route_list)

      _next_router, next_opts = click_auto
      expect(next_opts[:routes]).to eq(route_list)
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

    it 'clears the marking on Clear Train, Clear All, Reset and cleanup' do
      component.generate_last_routes!
      first, second = component.store[:routes]
      component.store(:selected_route, first, skip: true)
      buttons.fetch('Clear Train').call
      expect(component.store[:autofilled_routes]).to eq([second])

      buttons.fetch('Clear All').call
      expect(component.store[:autofilled_routes]).to be_empty

      component.generate_last_routes!
      buttons.fetch('Reset').call
      expect(component.store[:routes]).to be_empty
      expect(component.store[:autofilled_routes]).to be_empty

      component.generate_last_routes!
      component.cleanup
      expect(component.store[:autofilled_routes]).to be_empty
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
