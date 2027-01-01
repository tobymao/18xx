# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Uruguay::Game do
  let(:fixture) { File.join(FIXTURES_DIR, '18Uruguay', '18Uruguay_game_end_nationalized.json') }
  let(:game) { Engine::Game.load(fixture).maybe_raise! }

  it 'records nationalization rounds separately from the interrupted operating round' do
    game.players.each do |player|
      rounds = player.history.map(&:round)
      expect(rounds).to eq(rounds.uniq)
      expect(rounds[13..19]).to eq(['SR 6', 'NR 6.1', 'NR 6.2', 'NR 6.3', 'OR 6.1', 'OR 6.2', 'OR 6.3'])
    end

    history = game.players.find { |p| p.id == 10_874 }.history
    expect(history.select { |h| h.round.start_with?('NR ') }.map(&:value)).to eq([1292, 1292, 1007])
    expect(history.select { |h| h.round.start_with?('OR 6.') }.map(&:value)).to eq([997, 1054, 1169])
  end
end
