# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Depot do
    let(:game) { Game::G1817::Game.new(%w[a b c]) }
    let(:depot) { game.depot }

    def upcoming_names
      depot.upcoming.map(&:name).uniq
    end

    describe '#export_all!' do
      it 'exports every unlimited train of that name without generating more' do
        depot.export_all!('2')

        expect(upcoming_names.first).to eq('2+')
        expect(upcoming_names).not_to include('2')
      end
    end

    describe '#export!' do
      it 'replaces an exported unlimited train so the supply continues' do
        depot.export!

        expect(depot.upcoming.first.name).to eq('2')
      end
    end

    context 'with an unlimited train that has variants and several originals' do
      let(:game_class) do
        Class.new(Game::G18OE::Game) do
          def game_trains
            super.reject { |train| train[:name] == '7+7' && train[:num] == 'unlimited' }
          end

          def num_trains(train)
            train[:name] == '7+7' ? 'unlimited' : super
          end
        end
      end
      let(:game) { game_class.new(%w[a b c], seed: 1) }
      let(:corporation) { game.corporations.first }

      def level7_upcoming
        depot.upcoming.select { |t| t.sym == '7+7' }
      end

      def buy_level7!(variant)
        train = level7_upcoming.first
        train.variant = variant
        game.buy_train(corporation, train, :free)
        game.phase.buying_train!(corporation, train, depot)
      end

      it 'adds no clone when a variant is bought while originals remain' do
        originals = level7_upcoming

        buy_level7!('4D')

        expect(level7_upcoming).to eq(originals.drop(1))
      end

      it 'adds one clone of the base variant when the last original is bought as a variant' do
        level7_upcoming.size.times { buy_level7!('4D') }

        expect(level7_upcoming.map(&:name)).to eq(['7+7'])
      end

      it 'fires an event on a later original after variants are bought' do
        %w[4D 7+7 4D].each { |variant| buy_level7!(variant) }
        expect(game.level8_train_available?).to be(false)

        buy_level7!('4D')

        expect(game.level8_train_available?).to be(true)
      end
    end
  end
end
