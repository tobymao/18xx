# frozen_string_literal: true

require 'spec_helper'
require 'view/game/train_schedule'

describe View::Game::TrainSchedule do
  let(:component) { described_class.new(nil, game: game) }
  let(:rows) { {} }

  before do
    game.singleton_class.send(:public, :info_train_name, :info_train_price)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      children = props unless props.is_a?(Hash)
      rows[children.first.last] = Array(children[3]&.last).map(&:last) if tag == :tr
      [tag, children]
    end
    allow(component).to receive(:color_for)
    component.render
  end

  context 'when a variant becomes obsolete with its base train in 1846' do
    let(:game) { Engine::Game::G1846::Game.new(%w[a b c]) }

    it 'names the variant beside the base train' do
      expect(rows['6, 7/8']).to eq(['obsoletes 4, 3/5', 'rusts 2'])
    end

    it 'leaves the train variants unchanged' do
      variant = game.depot.trains.find { |train| train.name == '4' }.variants['3/5']

      expect(variant).not_to include(:obsolete_on)
    end
  end

  context 'when a variant rusts with its base train in 1848' do
    let(:game) { Engine::Game::G1848::Game.new(%w[a b c]) }

    it 'names the variant beside the base train' do
      expect(rows['4, 4+']).to eq(['rusts 2, 2+'])
    end
  end

  context 'when the variant bought decides what rusts in 18CZ' do
    let(:game) { Engine::Game::G18CZ::Game.new(%w[a b c]) }

    it 'names the variant that rusts each group of trains' do
      expect(rows['4f, 4+4f, 4Ef']).to eq(['4f rusts 2a, 2b', '4+4f rusts 2+2b, 2+2c'])
    end

    it 'leaves out the name when only the base train rusts anything' do
      expect(rows['4e, 3+3e, 3Ee']).to eq(['rusts 2a, 2b'])
    end
  end

  context 'when only a variant makes trains obsolete in 1833NE' do
    let(:game) { Engine::Game::G1833NE::Game.new(%w[a b c]) }

    it 'names the variant' do
      expect(rows['4/7, 3+3']).to eq(['3+3 obsoletes 2, 2+1'])
    end
  end

  context 'when a variant is left out of the schedule' do
    let(:game) do
      Engine::Game::G1889::Game.new(%w[a b c]).tap do |game|
        game.depot.trains.select { |train| train.name == '2' }.each do |train|
          train.add_variant({ name: '2 boosted', ignore_rust_obsolete_schedule: true })
        end
      end
    end

    it 'names only the base train' do
      expect(rows['4']).to eq(['rusts 2'])
    end
  end
end
