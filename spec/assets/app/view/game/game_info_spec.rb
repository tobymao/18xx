# frozen_string_literal: true

require 'spec_helper'
require 'view/game/game_info'

describe View::Game::GameInfo do
  let(:game) { Engine::Game::G1817::Game.new(%w[a b c]) }
  let(:component) { described_class.new(nil, game: game) }
  let(:nodes) { [] }

  before do
    game.singleton_class.send(:public, :info_available_train?, :info_train_name, :info_train_price)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      unless props.is_a?(Hash)
        children = props
        props = {}
      end
      nodes << [tag, children, props]
      [tag, children]
    end
    component.instance_variable_set(:@depot, game.depot)
  end

  def quantity_for_two_trains
    nodes.clear
    component.send(:trains)
    index = nodes.index { |tag, children| tag == :td && children.to_s.delete('→') == '2' }
    nodes[index + 2][1]
  end

  it 'shows infinity for unlimited trains while they remain' do
    expect(quantity_for_two_trains).to eq('∞')
  end

  it 'shows zero for unlimited trains once they are all exported' do
    game.depot.export_all!('2')

    expect(quantity_for_two_trains).to eq('0')
  end

  context 'when unlimited trains follow limited trains of the same type' do
    let(:game) { Engine::Game::G18OE::Game.new(%w[a b c]) }

    it 'describes the row by the unlimited train once the limited ones are gone' do
      corporation = game.corporations.first
      game.depot.upcoming.select { |train| train.sym == '7+7' }.each do |train|
        game.buy_train(corporation, train, :free)
        game.phase.buying_train!(corporation, train, game.depot)
      end
      component.send(:trains)
      index = nodes.index { |tag, children| tag == :td && children.to_s.delete('→').start_with?('7+7') }

      expect(nodes[index][1].delete('→')).to eq('7+7')
      expect(nodes[index + 2][1]).to eq('∞')
    end
  end

  describe 'past trains and events' do
    let(:game) { Engine::Game::G18NY::Game.new(%w[a b c]) }
    let(:dimmed) { { style: { color: 'dimmed' } } }

    before { component.instance_variable_set(:@dimmed_font_style, dimmed) }

    def event_names_with(props)
      nodes.select { |tag, _, node_props| tag == 'span.nowrap' && node_props == props }.map { |_, name| name }
    end

    def described_events_with(props)
      descriptions = game.class::EVENTS_TEXT.values.map(&:first)
      nodes.select { |tag, _, node_props| tag == :tr && node_props == props }
           .map { |_, cells| cells.first.last }
           .select { |text| descriptions.include?(text) }
    end

    def train_row_props(name)
      nodes.find { |tag, cells| tag == :tr && cells.first.last.to_s.delete('→') == name }.last
    end

    it 'shows events normally until they happen' do
      component.send(:trains)

      expect(event_names_with({})).to include('40% to Float')
      expect(event_names_with(dimmed)).to be_empty
      expect(described_events_with({})).to include('40% to Float')
    end

    it 'keeps events that have happened, dimmed' do
      %w[2H 4H 6H].each { |name| game.depot.export_all!(name) }
      component.send(:trains)

      expect(event_names_with(dimmed)).to include('40% to Float')
      expect(event_names_with({})).not_to include('40% to Float')
      expect(described_events_with(dimmed)).to include('40% to Float')
    end

    it 'dims only the trains that are sold out' do
      game.depot.export_all!('2H')
      component.send(:trains)

      expect(train_row_props('2H')).to eq(dimmed)
      expect(train_row_props('4H')).to eq({})
    end

    it 'keeps an event whose train has since left the game' do
      train = game.depot.upcoming.find { |t| t.events.any? { |event| event['type'] == 'float_40' } }
      game.phase.buying_train!(nil, train, game.depot)
      game.depot.forget_train(train)
      component.send(:trains)

      expect(event_names_with(dimmed)).to include('40% to Float')
    end
  end

  describe 'optional train columns' do
    def column_headers
      nodes.clear
      component.send(:trains)
      nodes.select { |tag, _| tag == :th }.map { |_, text| text }
    end

    def sell(trains)
      trains.each { |train| game.depot.remove_train(train) }
    end

    context 'when a train has an upgrade discount' do
      let(:game) { Engine::Game::G1836Jr30::Game.new(%w[a b c]) }

      it 'keeps the discount column once those trains are gone' do
        expect(column_headers).to include('Upgrade Discount')

        sell(game.depot.upcoming.select { |train| train.variants.values.any? { |variant| variant[:discount] } })

        expect(column_headers).to include('Upgrade Discount')
      end
    end

    context 'when a train is only available from a later phase' do
      let(:game) { Engine::Game::G1849::Game.new(%w[a b c]) }

      it 'keeps the available column once those trains are gone' do
        expect(column_headers).to include('Available')

        sell(game.depot.upcoming.select(&:available_on))

        expect(column_headers).to include('Available')
      end
    end

    context 'when only a variant has an availability phase' do
      let(:game) { Engine::Game::G1822::Game.new(%w[a b c]) }

      it 'leaves out the available column before and after the variant is bought' do
        expect(column_headers).not_to include('Available')

        train = game.depot.upcoming.first
        train.variant = '2'
        sell([train])

        expect(train.available_on).to eq('1')
        expect(column_headers).not_to include('Available')
      end
    end

    context 'when only reserved trains have an availability phase' do
      let(:game) { Engine::Game::G1825::Game.new(%w[a b], optional_rules: [:unit_3]) }

      it 'leaves out the available column' do
        expect(game.depot.trains.select(&:available_on).map(&:reserved).uniq).to eq([true])
        expect(column_headers).not_to include('Available')
      end
    end
  end
end
