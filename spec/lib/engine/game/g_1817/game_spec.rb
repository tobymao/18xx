# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1817::Game do
  it 'logs a bid before the players who drop out and the win' do
    game = described_class.new(%w[a b c])
    first, second = game.players
    company = game.round.active_step.available.first
    game.process_action(Engine::Action::Bid.new(first, company: company, price: company.value)).maybe_raise!
    game.process_action(Engine::Action::Bid.new(second, company: company, price: second.cash)).maybe_raise!

    messages = game.log.map(&:message)
    expect(messages[messages.index("b bids $420 for #{company.name}, bank will provide $0"), 4]).to eq(
      [
        "b bids $420 for #{company.name}, bank will provide $0",
        "a cannot bid $425 and is out of the auction for #{company.name}",
        "c cannot bid $425 and is out of the auction for #{company.name}",
        "b wins the auction for #{company.name} with a bid of $420",
      ]
    )
  end
end
