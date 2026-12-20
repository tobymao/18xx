# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE stock round (§4, §10)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { stock_round!(game) }
  let(:step) { round.active_step }
  let(:president) { round.current_entity }
  let(:major) { start_major!(game, 'LNWR', president) }
  let(:market) { game.stock_market }

  before { allow(game).to receive(:major_phase?).and_return(true) }

  def to_pool!(corporation, count)
    game.share_pool.transfer_shares(Engine::ShareBundle.new(corporation.ipo_shares.first(count)), game.share_pool)
  end

  def sell_one!(player, corporation)
    share = player.shares_of(corporation).reject(&:president).first
    act!(round, Engine::Action::SellShares.new(player, shares: [share], percent: share.percent))
  end

  def move(direction, coordinates)
    market.share_price(market.send(direction, major, coordinates)).price
  end

  it 'lets a broke regional president convert instead of auto-skipping them' do
    allow(game).to receive(:removable_regional?).and_return(false)
    regional = start_regional!(game, 'LNWR', president)
    president.set_cash(0, game.bank)

    expect(step.actions(president)).to include('pass')
    expect(step.actions(regional)).to include('convert')
  end

  it 'moves a major DOWN for a share sold (§4.4)' do
    take_treasury_shares!(game, president, major, 1)
    sell_one!(president, major)

    expect(major.share_price.price).to eq(70)
  end

  it 'pays the start-of-action share value for successive sales of the same major (§10.1)' do
    take_treasury_shares!(game, president, major, 3)
    price = major.share_price.price
    expected = major.share_price.coordinates
    3.times { expected = market.down(major, expected) }
    cash = president.cash

    sell_one!(president, major)
    expect(step.sellable_bundles(president, major).map(&:share_price).uniq).to eq([price])
    sell_one!(president, major)
    expect(president.cash).to eq(cash + (2 * price))
    expect(step.sellable_bundles(president, major).map(&:share_price).uniq).to eq([price])
    sell_one!(president, major)

    expect(president.cash).to eq(cash + (3 * price))
    expect(major.share_price.coordinates).to eq(expected)
  end

  it 'resets the locked share value on the next player turn (§10.1)' do
    take_treasury_shares!(game, president, major, 1)
    rival = game.players.find { |player| player != president }
    fund!(game, rival)
    game.share_pool.buy_shares(rival, major.ipo_shares.first)
    price = major.share_price.price

    sell_one!(president, major)
    pass_until!(round, rival)
    rival_price = major.share_price.price
    cash = rival.cash
    act!(round, Engine::Action::SellShares.new(rival, shares: [rival.shares_of(major).first], percent: 10))

    expect(rival_price).to be < price
    expect(rival.cash).to eq(cash + rival_price)
  end

  it 'keeps the Open Market at 50% or less (§10.1)' do
    take_treasury_shares!(game, president, major, 1)
    to_pool!(major, 5)

    expect(step.can_sell?(president, president.shares_of(major).reject(&:president).first.to_bundle)).to be(false)
  end

  it 'forbids buying back a major sold this round (§10.2)' do
    take_treasury_shares!(game, president, major, 1)
    sell_one!(president, major)

    expect(step.can_buy?(president, game.share_pool.shares_of(major).first.to_bundle)).to be(false)
  end

  it 'charges a president at 60% double share value from the Open Market (§10.2)' do
    take_treasury_shares!(game, president, major, 4)
    to_pool!(major, 1)
    bundle = game.share_pool.shares_of(major).first.to_bundle

    expect(step.can_gain?(president, bundle)).to be(true)
    expect(step.modify_purchase_price(bundle)).to eq(major.share_price.price * 2)
  end

  it 'raises sold out majors and nationals but not regionals or minors at the end of the round (§4.4)' do
    regional = start_regional!(game, 'PLM', president)
    minor = game.corporation_by_id('K')

    expect([major, regional, minor].map { |c| game.sold_out_increase?(c) }).to eq([true, false, false])
  end

  it 'moves UP on the top row to the RIGHT (§4.4)' do
    expect(move(:up, [0, 5])).to eq(150)
  end

  it 'does not move UP or RIGHT from £550 (§4.4)' do
    expect(move(:up, [0, 18])).to eq(550)
    expect(move(:right, [0, 18])).to eq(550)
  end

  it 'moves RIGHT off the end of a row UP (§4.4)' do
    expect(move(:right, [2, 15])).to eq(350)
  end

  it 'moves LEFT off the start of a row DOWN (§4.4)' do
    expect(move(:left, [6, 0])).to eq(40)
  end

  it 'does not move LEFT from £30 (§4.4)' do
    expect(move(:left, [8, 0])).to eq(30)
  end

  it 'does not move DOWN from the bottom row (§4.4)' do
    expect(move(:down, [8, 2])).to eq(50)
  end
end
