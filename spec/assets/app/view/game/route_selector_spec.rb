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
    let(:game_data) { { 'mode' => :hotseat } }
    let(:component) do
      described_class.new(nil, game: game, game_data: game_data, autorouter: running ? router : nil,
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

    describe 'Auto hint' do
      let(:running) { false }
      let(:hint) { 'Auto skips existing routes. Clear All first to reroute.' }

      before { allow(component).to receive(:route_prop).and_return('#000000') }

      it 'is shown when Auto is offered' do
        expect(component.render.flatten).to include(hint)
      end

      context 'when Auto is not offered' do
        let(:game_data) { { 'mode' => :multi } }

        it 'is not shown' do
          expect(component.render.flatten).not_to include(hint)
        end
      end
    end

    context 'when the entity has no route trains' do
      let(:running) { false }
      let(:game) do
        fixture = 'public/fixtures/18Uruguay/18Uruguay_game_end_bankrupt.json'
        Engine::Game.load(JSON.parse(File.read(fixture)), at_action: 374)
      end
      let(:game_data) { { 'mode' => :hotseat } }

      it 'does not offer Auto' do
        expect(buttons).not_to have_key('Auto')
        expect(buttons).to have_key('Submit $0')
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
end
