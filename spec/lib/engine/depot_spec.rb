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
  end
end
