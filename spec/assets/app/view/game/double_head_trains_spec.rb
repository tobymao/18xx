# frozen_string_literal: true

require 'spec_helper'
require 'lib/settings'
require 'view/game/double_head_trains'

describe View::Game::DoubleHeadTrains do
  let(:corporation) { double('corporation') }
  let(:first_train) { double('first_train', name: '4+3', id: '4-2') }
  let(:second_train) { double('second_train', name: '4+3', id: '4-4') }
  let(:step) { double('step', an: 'an') }
  let(:game) do
    double('game',
           active_step: step,
           current_entity: corporation,
           round: double('round', current_entity: corporation),
           double_head_candidates: [first_train, second_train],
           distance: [4, 3])
  end
  let(:component) do
    described_class.new(nil,
                        game: game,
                        selected_trains: { first_train => true, second_train => true })
  end

  before do
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      [tag, props, children]
    end
  end

  def find_button(node)
    return node if node.is_a?(Array) && node[0] == :button
    return unless node.is_a?(Array)

    node.each do |child|
      found = find_button(child)
      return found if found
    end

    nil
  end

  it 'submits the combined train and clears the stored route state' do
    button = find_button(component.render)
    expect(button[1][:attrs][:disabled]).to be_falsey
    expect(button[2]).to eq('Form an 8+6 train')

    expect(component).to receive(:process_action) do |action|
      expect(action).to be_a(Engine::Action::DoubleHeadTrains)
      expect(action.trains).to eq([first_train, second_train])
    end

    button[1][:on][:click].call

    expect(component.store[:routes]).to eq([])
    expect(component.store[:selected_route]).to be_nil
  end
end
