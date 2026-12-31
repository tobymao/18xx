# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Rhl::Game do
  it 'does not carry the train event of the Ratingen variant over to other games' do
    described_class.new(%w[a b c], optional_rules: [:ratingen_variant])
    game = described_class.new(%w[a b c])

    expect(game.train_by_id('3-0').events).to be_empty
  end
end
