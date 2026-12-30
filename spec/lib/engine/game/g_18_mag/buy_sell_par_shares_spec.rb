# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Mag::Game do
  let(:game) { Engine::Game::G18Mag::Game.new(%w[a b c d], optional_rules: [:new_major]) }

  def advance_to_stock_round
    until game.round.stock?
      if game.round.is_a?(Engine::Round::Draft)
        selection = game.round.active_step.available.find { |x| !(x.respond_to?(:name) && x.name == 'CIWL') }
        type = %i[minor corporation company].find { |t| selection.public_send("#{t}?") }
        game.process_action(Engine::Action::Bid.new(game.current_entity, **{ type => selection }, price: 0))
      else
        game.process_action(Engine::Action::Pass.new(game.current_entity))
      end
    end
    game.players.each { |player| game.bank.spend(500, player) }
  end

  def buy_ciwl_20s(count)
    count.times do
      player = game.current_entity
      share = game.share_pool.shares_of(game.ciwl).find { |s| s.percent == 20 }
      game.process_action(Engine::Action::BuyShares.new(player, shares: share))
    end
  end

  before do
    advance_to_stock_round
  end

  it 'does not allow a player without a CIWL share to buy the director share' do
    buy_ciwl_20s(3)
    player = game.current_entity
    president_share = game.share_pool.shares_of(game.ciwl).first

    expect(game.round.active_step.can_buy?(player, president_share.to_bundle)).to be(false)

    game.process_action(Engine::Action::BuyShares.new(player, shares: president_share))

    expect(game.exception).to be_a(Engine::GameError)
    expect(player.percent_of(game.ciwl)).to eq(0)
    expect(game.ciwl.owner).to eq(game.share_pool)
  end

  it 'does not allow a player holding one 20% share to buy the director share directly' do
    buy_ciwl_20s(3)
    game.process_action(Engine::Action::Pass.new(game.current_entity))
    player = game.current_entity
    president_share = game.share_pool.shares_of(game.ciwl).first

    game.process_action(Engine::Action::BuyShares.new(player, shares: president_share))

    expect(game.exception).to be_a(Engine::GameError)
    expect(player.percent_of(game.ciwl)).to eq(20)
    expect(player.shares_of(game.ciwl).map(&:percent)).to eq([20])
  end

  it 'exchanges a 20% share for the director share when no 20% share remains in the market' do
    buy_ciwl_20s(3)
    game.process_action(Engine::Action::Pass.new(game.current_entity))
    player = game.current_entity
    old_share = player.shares_of(game.ciwl).first
    president_share = game.share_pool.shares_of(game.ciwl).first
    price = game.ciwl.share_price.price
    cash = player.cash

    expect(game.round.actions_for(player)).to include('buy_shares')
    swap = game.round.active_step.swap_buy(player, game.ciwl, president_share)
    expect(swap).to eq(old_share)

    game.process_action(Engine::Action::BuyShares.new(player, shares: president_share, swap: swap))

    expect(game.exception).to be_nil
    expect(player.percent_of(game.ciwl)).to eq(40)
    expect(player.shares_of(game.ciwl).map(&:percent)).to eq([40])
    expect(game.share_pool.shares_of(game.ciwl)).to eq([old_share])
    expect(player.cash).to eq(cash - price)
    expect(game.ciwl.owner).to eq(player)
  end

  it 'exchanges two 20% shares for the director share when a player reaches 40%' do
    buy_ciwl_20s(1)
    3.times { game.process_action(Engine::Action::Pass.new(game.current_entity)) }
    player = game.current_entity

    buy_ciwl_20s(1)

    expect(game.exception).to be_nil
    expect(player.percent_of(game.ciwl)).to eq(40)
    expect(player.shares_of(game.ciwl).map(&:percent)).to eq([40])
    expect(game.ciwl.presidents_share.owner).to eq(player)
    expect(game.share_pool.shares_of(game.ciwl).map(&:percent)).to eq([20, 20, 20])
  end

  it 'does not offer the swap while a 20% share is still in the market' do
    buy_ciwl_20s(1)
    3.times { game.process_action(Engine::Action::Pass.new(game.current_entity)) }
    player = game.current_entity
    president_share = game.share_pool.shares_of(game.ciwl).find(&:president)

    expect(game.round.active_step.swap_buy(player, game.ciwl, president_share)).to be_nil
  end
end
