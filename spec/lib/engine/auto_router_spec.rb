# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::AutoRouter do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:corporation) { game.corporations.first }

  it 'under MRI, where JS::Error is undefined, lets an error that is not a StandardError escape #compute' do
    allow(game).to receive(:route_trains).and_raise(NotImplementedError, 'missing title hook')

    expect { described_class.new(game).compute(corporation) }.to raise_error(NotImplementedError, 'missing title hook')
  end

  describe '#path with routes passed in' do
    let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374) }
    let(:corporation) { game.round.active_step.current_entity }
    let(:trains) { game.route_trains(corporation).sort_by(&:price) }
    let(:passed_train) { trains.last }
    let(:other_train) { trains.first }
    let(:passed_route) { described_class.new(game).path(trains, corporation).first[passed_train].first }

    def bitfields_overlap?(a, b)
      a.zip(b).any? { |x, y| (x.to_i & y.to_i).nonzero? }
    end

    it "keeps the passed-in route as its train's only candidate and walks the other trains around it" do
      train_routes, timed_out = described_class.new(game).path(trains, corporation, routes: [passed_route])

      expect(timed_out).to be(false)
      expect(train_routes[passed_train].size).to eq(1)
      expect(train_routes[passed_train].first).to equal(passed_route)
      expect(train_routes[other_train]).not_to be_empty
      train_routes[other_train].each do |route|
        expect(route.paths & passed_route.paths).to be_empty
        expect(bitfields_overlap?(route.bitfield, passed_route.bitfield)).to be(false)
      end
    end
  end
end
