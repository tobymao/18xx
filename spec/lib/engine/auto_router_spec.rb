# frozen_string_literal: true

require 'spec_helper'
require './lib/engine/auto_router'

describe Engine::AutoRouter do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:corporation) { game.corporations.first }

  it 'lets errors that are not StandardErrors escape #compute unchanged' do
    allow(game).to receive(:route_trains).and_raise(NotImplementedError, 'missing title hook')

    expect { described_class.new(game).compute(corporation) }.to raise_error(NotImplementedError, 'missing title hook')
  end
end
