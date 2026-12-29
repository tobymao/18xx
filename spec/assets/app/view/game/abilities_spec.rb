# frozen_string_literal: true

require 'spec_helper'
require 'view/game/abilities'

describe View::Game::Abilities do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:company) { game.companies.first }
  let(:first) { game.corporations[0] }
  let(:second) { game.corporations[1] }
  let(:step) do
    double(entity_choices_ability: {
             first => { 'first:a' => 'First A', 'first:b' => 'First B' },
             second => { 'second:a' => 'Second A' },
           })
  end
  let(:nodes) { [] }
  let(:actions) { [] }

  def render_choices(selected_corporation)
    component = described_class.new(nil, game: game, selected_company: company,
                                         selected_corporation: selected_corporation)
    allow(game.round).to receive(:step_for).with(company, 'choose_ability').and_return(step)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      nodes << [tag, props, children]
      [tag, props, children]
    end
    allow(component).to receive(:store)
    allow(component).to receive(:process_action) { |action| actions << action }
    component.send(:render_ability_choice_buttons)
  end

  def buttons
    nodes.select { |tag, _, _| tag == 'button' }
  end

  it 'renders a card for each entity and no choices until one is selected' do
    render_choices(nil)

    expect(nodes.count { |tag, _, _| tag == View::Game::Corporation }).to eq(2)
    expect(buttons).to be_empty
  end

  it 'renders the choices of the selected entity and submits the chosen one' do
    render_choices(first)

    expect(buttons.map(&:last)).to eq(['First A', 'First B'])

    buttons.last[1][:on][:click].call
    expect(actions.map(&:choice)).to eq(['first:b'])
    expect(actions.map(&:entity)).to eq([company])
  end
end
