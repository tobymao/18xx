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
