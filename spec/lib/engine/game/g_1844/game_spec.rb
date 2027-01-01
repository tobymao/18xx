# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1844::Game do
  it 'logs a bid before the players who drop out and the win' do
    game = described_class.new(%w[a b c])
    first, second = game.players
    company = game.round.active_step.available.first
    game.process_action(Engine::Action::Bid.new(first, company: company, price: company.min_bid)).maybe_raise!
    game.process_action(Engine::Action::Bid.new(second, company: company, price: second.cash)).maybe_raise!

    messages = game.log.map(&:message)
    expect(messages[messages.index("b bids 800 SFR for #{company.name}"), 4]).to eq(
      [
        "b bids 800 SFR for #{company.name}",
        "a cannot bid 805 SFR and is out of the auction for #{company.name}",
        "c cannot bid 805 SFR and is out of the auction for #{company.name}",
        "b wins the auction for #{company.name} with a bid of 800 SFR",
      ]
    )
  end
end
