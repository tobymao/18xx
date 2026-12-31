# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1840::Game do
  it 'logs a bid before the players who drop out and the win' do
    game = described_class.new(%w[a b c])
    first, second = game.players
    company = game.round.active_step.available.first
    game.process_action(Engine::Action::Bid.new(first, company: company, price: company.min_bid)).maybe_raise!
    game.process_action(Engine::Action::Bid.new(second, company: company, price: second.cash)).maybe_raise!

    messages = game.log.map(&:message)
    expect(messages[messages.index("b bids 300 for #{company.name}"), 4]).to eq(
      [
        "b bids 300 for #{company.name}",
        "a cannot bid 305 and is out of the auction for #{company.name}",
        "c cannot bid 305 and is out of the auction for #{company.name}",
        "b wins the auction for #{company.name} with a bid of 300",
      ]
    )
  end

  describe '218809' do
    it 'logs a tram auction bid before the corporations that drop out and the win' do
      game = fixture_at_action(111, clear_cache: true)
      corporation = game.round.active_step.auctioning_corporation
      bidder = game.round.current_entity
      game.process_action(Engine::Action::Bid.new(bidder, corporation: corporation, price: 600)).maybe_raise!

      expect(game.log.map(&:message).grep(/ for 18\b/).last(3)).to eq(
        [
          'BBG (Player 3) bids 600 for 18',
          'WT cannot bid 605 and is out of the auction for 18',
          'BBG (Player 3) wins the auction for 18 with a bid of 600',
        ]
      )
    end

    describe 'available_hexes' do
      it 'includes hexes with Stadtbahnen tokens' do
        game = fixture_at_action(861)

        # Stadtbahnen tokens on A13, B10, C7, D12, E23, I9, I15
        expect(game).to have_available_hexes(%w[A13 A29 B10 B22 B24 B26 B28 C23 C25 C27 C29 C7
                                                D12 D22 D24 D26 D28 E23 E25 E27 F28 F30 G27 G29 H28 H30 I15 I9])
      end

      it 'includes layable and tokenable hexes' do
        game = fixture_at_action(896)

        expect(game).to have_available_hexes(%w[A13 A29 B22 B24 B26 B28 C23 C25 C27 C29 D12 D22
                                                D24 D26 D28 E23 E25 E27 F28 F30 G27 G29 H28 H30 I15 I9])
      end

      it 'after upgrading a tile, still includes tokenable hexes and Stadtbahnen token hexes' do
        game = fixture_at_action(897)

        expect(game).to have_available_hexes(%w[A13 A29 D12 D20 D22 D24 E21 E23 F28 I15 I9])
      end
    end
  end
end
