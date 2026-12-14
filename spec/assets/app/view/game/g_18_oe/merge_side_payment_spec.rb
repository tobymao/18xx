# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/g_18_oe/merge_side_payment'

describe View::Game::G18OE::MergeSidePayment do
  include G18OESpecHelpers

  let(:game) { new_game({ 1 => 'a', 2 => 'b', 3 => 'c' }) }
  let(:round) { stock_round!(game) }
  let(:player_a) { game.players[0] }
  let(:player_b) { game.players[1] }
  let(:lnwr) { start_major!(game, 'LNWR', player_a) }
  let(:minor_b) { start_minor!(game, 'B', player_b, 'SP') }
  let(:minor_d) { start_minor!(game, 'D', player_a, 'RU') }
  let(:step) { round.active_step }
  let(:minor) { minor_b }
  let(:stored) { {} }
  let(:nodes) { [] }
  let(:component) { described_class.new(nil, game: game, step: step, major: lnwr, minor: minor, **stored) }

  before do
    round
    allow(game).to receive(:major_phase?).and_return(true)
    game.phase.next!
    lnwr
    minor_b
    minor_d
    act!(round, Engine::Action::Choose.new(player_a, choice: lnwr.id))
    component.define_singleton_method(:Native) { |event| event }
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
  end

  def row
    component.render[2]
  end

  def tagged(tag)
    nodes.select { |node| node[0] == tag }
  end

  def options
    tagged(:option)
  end

  def price_input
    tagged(:input).first
  end

  def event(value)
    { 'target' => { 'value' => value } }
  end

  it 'names the merge terms view only when a candidate belongs to another player' do
    expect(step.merge_terms_view).to eq('side_payment')

    allow(step).to receive(:mergeable_entities).and_return([minor_d])

    expect(step.merge_terms_view).to be_nil
  end

  context 'when no minor is selected' do
    let(:minor) { nil }

    it 'renders an empty row' do
      expect(row).to eq([])
    end
  end

  context 'when the player\'s own minor is selected' do
    let(:minor) { minor_d }

    it 'renders an empty row' do
      expect(row).to eq([])
    end
  end

  it 'defaults to no payment with no amount field' do
    expect(row.map(&:first)).to eq(%i[label select])
    expect(options.map(&:last)).to eq(['No payment', 'a pays b', 'b pays a'])
    expect(options.first[1][:props][:selected]).to be(true)
    expect(tagged(:select).first[1][:key]).to include(minor_b.id)
    expect(price_input).to be_nil
  end

  it 'stores the chosen payer and clears any entered terms' do
    allow(component).to receive(:store)
    component.render

    tagged(:select).first[1][:on][:change].call(event(player_b.id.to_s))

    expect(component).to have_received(:store).with(:merge_terms, nil, skip: true)
    expect(component).to have_received(:store).with(:merge_side_payer, [minor_b, player_a, player_b])
  end

  context 'when a payer is chosen' do
    let(:stored) { { merge_side_payer: [minor_b, player_a, player_b] } }

    it 'shows an empty amount field capped at the payer\'s cash' do
      expect(row.map(&:first)).to eq(%i[label select input span])
      expect(options.find { |node| node.last == 'b pays a' }[1][:props][:selected]).to be(true)
      expect(price_input[1][:attrs][:max]).to eq(player_b.cash)
      expect(price_input[1][:props][:value]).to eq('')
      expect(price_input[1][:key]).to include(minor_b.id, player_b.id.to_s)
    end

    it 'stores the entered price as the merge terms without re-rendering' do
      allow(component).to receive(:store)
      component.render

      price_input[1][:on][:input].call(event('75'))
      price_input[1][:on][:input].call(event(''))

      expect(component).to have_received(:store).with(:merge_terms, [minor_b, { price: 75, payer: player_b }], skip: true)
      expect(component).to have_received(:store).with(:merge_terms, nil, skip: true)
    end
  end

  context 'when terms were already entered' do
    let(:stored) do
      { merge_side_payer: [minor_b, player_a, player_b], merge_terms: [minor_b, { price: 75, payer: player_b }] }
    end

    it 'shows the entered price' do
      component.render

      expect(price_input[1][:props][:value]).to eq('75')
    end
  end

  context 'when the payer was chosen for a different minor' do
    let(:stored) { { merge_side_payer: [minor_d, player_a, player_b] } }

    it 'resets to no payment' do
      component.render

      expect(options.first[1][:props][:selected]).to be(true)
      expect(price_input).to be_nil
    end
  end

  context 'when the payer was chosen by a different initiator' do
    let(:stored) { { merge_side_payer: [minor_b, player_b, player_b] } }

    it 'resets to no payment' do
      component.render

      expect(price_input).to be_nil
    end
  end
end
