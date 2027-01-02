# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18SJ::Game do
  it 'does not carry the phases of the Oscarian Era variant over to other games' do
    described_class.new(%w[a b c], optional_rules: [:oscarian_era])
    game = described_class.new(%w[a b c])

    expect(game.phase.phases.find { |phase| phase[:name] == '5' }[:status]).to eq(['fullcap'])
  end
end
