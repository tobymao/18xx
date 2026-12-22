# frozen_string_literal: true

require './spec/spec_helper'
require 'lib/hex_choice_selector'
require 'view/game/hex_choice_selector'

module View
  module Game
    describe HexChoiceSelector do
      let(:game) { Engine::Game::GFrost1831::Game.new(%w[a b c], id: 1) }
      let(:gua) { game.corporation_by_id('GUA') }
      let(:exp) { game.corporation_by_id('EXP') }
      let(:cm) { game.corporation_by_id('CM') }
      let(:hex) { game.hex_by_id('G14') }
      let(:choices) { { 'G14:GUA' => gua, 'G14:EXP' => exp } }
      let(:component) do
        described_class.new(nil, game: game, tile_selector: Lib::HexChoiceSelector.new(hex, choices, [0, 0], cm))
      end
      let(:nodes) { [] }

      def nodes_with(tag)
        nodes.select { |node_tag, _| node_tag == tag }.map(&:last)
      end

      before do
        allow(component).to receive(:h) do |tag, props = {}, children = nil|
          nodes << [tag, props]
          [tag, props, children]
        end
        allow(component).to receive(:setting_for).and_return(false)
        allow(component).to receive(:store)
        allow(component).to receive(:process_action)
      end

      it 'shows the logo of each entity choice around the hex and submits the clicked one' do
        component.render
        logos = nodes_with(:img)

        expect(logos.map { |props| props[:attrs] }).to eq([{ src: gua.logo, title: 'Guardians' },
                                                           { src: exp.logo, title: 'Expansionists' }])

        logos.last[:on][:click].call

        expect(component).to have_received(:store).with(:tile_selector, nil, skip: true)
        expect(component).to have_received(:process_action) do |action|
          expect([action.entity, action.choice]).to eq([cm, 'G14:EXP'])
        end
      end

      context 'with text choices' do
        let(:choices) { { 'explore' => 'Explore', 'skip' => 'Skip' } }

        it 'shows a button for each choice and a Cancel button that clears the selection' do
          component.render
          buttons = nodes_with('button.no_margin')

          expect(nodes_with(:img)).to be_empty
          expect(buttons.map { |props| props[:props][:innerHTML] }).to eq(%w[Explore Skip ✖])

          buttons.last[:on][:click].call

          expect(component).to have_received(:store).with(:tile_selector, nil)
          expect(component).not_to have_received(:process_action)
        end
      end
    end
  end
end
