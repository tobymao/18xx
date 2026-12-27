# frozen_string_literal: true

require './spec/spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/route_helpers'
require 'view/game/hex'

module View
  module Game
    describe Hex do
      include_context 'with 18OE route helpers'

      let(:corp) { game.corporation_by_id('BJV') }
      let(:train) { buy_train!('3') }
      let(:route) { Engine::Route.new(game, game.phase, train, routes: []).tap { |r| r.routes = [r] } }
      let(:christiania) { game.hex_by_id('C48') }
      let(:component) do
        described_class.new(nil, hex: christiania, actions: ['run_routes'], clickable: true, game: game, selected_route: route)
      end

      before do
        token!('C48', corp)
        allow(game).to receive(:active_step).and_return(double('Step', current_actions: ['run_routes']))
        allow(component).to receive(:store)
      end

      it 'touches the only city of a pathless hex in the Route step (row 22)' do
        component.on_hex_click
        expect(route.last_node).to eq(christiania.tile.cities.first)
      end
    end

    describe Hex do
      let(:faded_game) { Engine::Game::G18OERUAHIT::Game.new(%w[a b], seed: 1) }
      let(:faded_hex) { faded_game.map_faded_hexes.find { |hex| hex.id == 'M28' } }

      it 'draws a faded out-of-play hex without a click handler' do
        component = described_class.new(nil, hex: faded_hex, game: faded_game, faded: true)
        allow(component).to receive(:setting_for).and_return(false)
        nodes = []
        allow(component).to receive(:h) do |tag, props = {}, children = nil|
          nodes << [tag, props, children]
          [tag, props, children]
        end

        component.render

        root = nodes.find { |_, props, _| props.is_a?(Hash) && props.dig(:attrs, :fill) == '#e0e0e0' }
        expect(root).not_to be_nil
        expect(root[1][:attrs]).to include(fill: '#e0e0e0', stroke: '#bdbdbd')
        expect(root[1]).not_to have_key(:on)
      end
    end

    describe Hex do
      let(:game) { Engine::Game::GFrost1831::Game.new(%w[a b c], id: 1) }
      let(:hex) { game.hex_by_id('G14') }
      let(:choices) { { 'G14:GUA' => game.corporation_by_id('GUA') } }
      let(:cm) { game.corporation_by_id('CM') }
      let(:step) { double('Step', choices: {}) }
      let(:component) do
        described_class.new(nil, hex: hex, actions: ['choose'], clickable: true, game: game, entity: cm)
      end

      before do
        allow(step).to receive(:hex_choices).with(cm, hex).and_return(choices)
        allow(game.round).to receive(:active_step).and_return(step)
        allow(component).to receive(:store)
        allow(component).to receive(:process_action)
      end

      it 'selects the hex without an action when the step offers choices for it' do
        component.on_hex_click

        expect(component).to have_received(:store) do |key, selector|
          expect(key).to eq(:tile_selector)
          expect(selector).to be_a(Lib::HexChoiceSelector)
          expect([selector.hex, selector.choices, selector.entity]).to eq([hex, choices, cm])
        end
        expect(component).not_to have_received(:process_action)
      end

      it 'draws the hex tile when it is selected for a choice while lay_tile is also offered' do
        selector = Lib::HexChoiceSelector.new(hex, choices, [0, 0], cm)
        selected = described_class.new(nil, hex: hex, actions: %w[choose lay_tile], clickable: true, game: game,
                                            entity: cm, tile_selector: selector)
        tiles = []
        allow(selected).to receive(:setting_for).and_return(false)
        allow(selected).to receive(:h) do |tag, props = {}, children = nil|
          tiles << props[:tile] if tag == Tile
          [tag, props, children]
        end

        selected.render

        expect(tiles).to eq([hex.tile])
      end
    end
  end
end
