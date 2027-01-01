# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSteamOverHolland::Game do
  let(:game) { described_class.new(%w[a b c], seed: 1) }

  def pass_current(game)
    game.process_action(Engine::Action::Pass.new(game.current_entity)).maybe_raise!
  end

  def win_current(game)
    company = game.active_step.companies.first
    game.process_action(
      Engine::Action::Bid.new(game.current_entity, price: company.min_bid, company: company),
    ).maybe_raise!
    2.times { pass_current(game) }
  end

  it 'auctions the next company to the next player when everyone passes on the first' do
    3.times { pass_current(game) }

    expect(game.round).to be_a(Engine::Round::Auction)
    expect(game.active_step.companies.map(&:sym)).to eq(%w[VES W])
    expect(game.current_entity.name).to eq('b')
  end

  it 'ends the auction without error when everyone passes on the last company' do
    win_current(game)
    win_current(game)
    expect(game.active_step.companies.map(&:sym)).to eq(%w[W])

    3.times { pass_current(game) }

    expect(game.round).to be_a(Engine::Round::Stock)
    expect(game.players.flat_map(&:companies).map(&:sym)).to eq(%w[KKI VES])
  end
end
