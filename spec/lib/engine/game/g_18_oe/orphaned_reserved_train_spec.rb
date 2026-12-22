# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE orphaned reserved 2+2 (§11.6.1)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }

  def works_2_2s
    game.depot.upcoming.select { |train| train.name == '2+2' }
  end

  it 'moves an unfulfilled major’s reserved 2+2 to the Open Market when it becomes a national' do
    major = start_major!(game, 'LNWR', player)
    orphan = works_2_2s.first

    game.form_national!(major)

    expect(game.depot.discarded).to include(orphan)
    expect(game.reserved_train?(orphan)).to be(false)
  end

  it 'keeps a fulfilled major’s reserved 2+2s in the Locomotive Works when it becomes a national' do
    major = start_major!(game, 'LNWR', player)
    game.fulfill_train_obligation!(major)

    expect { game.form_national!(major) }.not_to(change { works_2_2s.size })
  end

  it 'requires an unfulfilled railroad to buy its 2+2 from the Locomotive Works' do
    major = start_major!(game, 'LNWR', player)
    open_market = works_2_2s.first
    game.buy_train(start_regional!(game, 'GWR', game.players[1]), open_market, :free)
    game.depot.reclaim_train(open_market)
    step = round_step(operate_as!(enter_round!(game, game.operating_round(1)), major), Engine::Game::G18OE::Step::BuyTrain)

    expect(step.buyable_trains(major)).not_to include(open_market)
    expect(step.buyable_trains(major).map(&:name)).to eq(['2+2'])
  end
end
