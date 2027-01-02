# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Phase do
    describe '#fired_events' do
      let(:game) { Game::G18NY::Game.new(%w[a b c]) }
      let(:train) { game.depot.upcoming.find { |t| !t.events.empty? } }

      it 'starts empty' do
        expect(game.phase.fired_events).to be_empty
      end

      it 'records each event once, in order, when its train is bought' do
        types = train.events.map { |event| event['type'] }

        2.times { game.phase.buying_train!(nil, train, game.depot) }

        expect(game.phase.fired_events.map { |fired_train, event| [fired_train, event['type']] })
          .to eq(types.map { |type| [train, type] })
        expect(train.events).to be_empty
      end

      it 'leaves out events the game cancels before they happen' do
        train.events.clear
        game.phase.buying_train!(nil, train, game.depot)

        expect(game.phase.fired_events).to be_empty
      end
    end
  end
end
