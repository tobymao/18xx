# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Step::UpwardsAuction do
  it 'logs a bid before the players who drop out and the win' do
    game = Engine::Game::GSystem18::Game.new(%w[a b c], optional_rules: [:map_Scotland])
    first, second = game.players
    company = game.round.active_step.available.first
    game.process_action(Engine::Action::Bid.new(first, company: company, price: company.min_bid)).maybe_raise!
    game.process_action(Engine::Action::Bid.new(second, company: company, price: second.cash)).maybe_raise!

    messages = game.log.map(&:message)
    expect(messages[messages.index('b bids $575 for Aberdeen Ferry'), 4]).to eq(
      [
        'b bids $575 for Aberdeen Ferry',
        'a cannot bid $580 and is out of the auction for Aberdeen Ferry',
        'c cannot bid $580 and is out of the auction for Aberdeen Ferry',
        'b wins the auction for Aberdeen Ferry with a bid of $575',
      ]
    )
  end
end
