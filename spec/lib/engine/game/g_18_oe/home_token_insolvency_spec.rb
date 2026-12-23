# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE minor home token insolvency (§9.1, §11.6.5)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:round) { enter_round!(game, game.stock_round) }
  let(:minor) { game.corporation_by_id('H') }

  def prepare!(president_cash:)
    game.hexes.each { |hex| hex.tile.patronage = nil }
    game.minor_available_regions = { 'UK' => 2 }
    player.spend(player.cash - president_cash, game.bank) if player.cash > president_cash
    fund!(game, minor, 20)
    give_company!(player, game.company_by_id('H'))
    price = round.active_step.get_par_prices(player, minor).first
    act!(round, Engine::Action::Par.new(player, corporation: minor, share_price: price))
  end

  def place_home!
    city = game.home_token_locations(minor).first.tile.cities.first
    act!(round, Engine::Action::PlaceToken.new(minor, city: city, slot: 0))
    city
  end

  it 'applies first-round insolvency when the president cannot cover the shortfall' do
    prepare!(president_cash: 2)

    expect(game.home_token_insolvent?(minor, 'UK')).to be(true)
    city = place_home!

    expect(minor.cash).to eq(0)
    expect(player.cash).to eq(120)
    expect(game.insolvent?(minor)).to be(true)
    expect(game.insolvency_debt(minor)).to eq(18)
    expect(game.insolvent_purchase_price(minor)).to eq(138)
    expect(minor.owner).to be_nil
    expect(minor.presidents_share.owner).to eq(game.share_pool)
    expect(game.minor_floated_regions['H']).to eq('UK')
    expect(city.tokened_by?(minor)).to be(true)
    expect(minor.tokens.first.price).to eq(40)
    expect(game.operating_order).not_to include(minor)
    expect(game.status_array(minor)).to include(['Insolvent: £138 due'])
    expect(round.pending_tokens).to be_empty
    log = game.log.map(&:message)
    expect(log).to include("#{player.name} moves £2 into H's treasury")
    expect(log).to include('H receives UK track rights for £40 with £18 unpaid')
    expect(log).to include("H's charter goes to the Open Market")
    expect(log).to include("#{player.name} receives £120 for the charter")
    expect(log).to include('H is dormant until a player buys it (§11.6.5)')
  end

  it 'keeps the normal shortfall path when the president can cover it' do
    prepare!(president_cash: 20)

    expect(game.home_token_insolvent?(minor, 'UK')).to be(false)
    place_home!

    expect(minor.cash).to eq(0)
    expect(player.cash).to eq(0)
    expect(game.insolvent?(minor)).to be(false)
    expect(minor.owner).to eq(player)
  end
end
