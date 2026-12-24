# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE Auto Buy share price (§10.2)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:president) { game.players.first }
  let(:major) { start_major!(game, 'LNWR', president) }

  before do
    allow(game).to receive(:major_phase?).and_return(true)
    major
  end

  def to_pool!(corporation, count)
    game.share_pool.transfer_shares(Engine::ShareBundle.new(corporation.ipo_shares.first(count)), game.share_pool)
  end

  def enable_auto_buy!(corporation, until_condition)
    program = Engine::Action::ProgramBuyShares.new(
      president,
      corporation: corporation,
      until_condition: until_condition,
      from_market: true,
      auto_pass_after: false
    )
    game.process_action(program, add_auto_actions: true).maybe_raise!
    program
  end

  it 'charges the modified price to an over-cap president' do
    take_treasury_shares!(game, president, major, 4)
    to_pool!(major, 2)
    stock_round!(game)
    price = major.share_price.price
    cash = president.cash

    program = enable_auto_buy!(major, 7)
    auto = program.auto_actions.find { |action| action.is_a?(Engine::Action::BuyShares) }

    expect(auto.bundle.share_price).to eq(price * 2)
    expect(president.cash).to eq(cash - (price * 2))
    expect(president.percent_of(major)).to eq(70)
  end

  it 'leaves an ordinary Auto Buy at the normal price' do
    take_treasury_shares!(game, president, major, 1)
    to_pool!(major, 2)
    stock_round!(game)
    price = major.share_price.price
    cash = president.cash

    program = enable_auto_buy!(major, 4)
    auto = program.auto_actions.find { |action| action.is_a?(Engine::Action::BuyShares) }

    expect(auto.bundle.share_price).to be_nil
    expect(president.cash).to eq(cash - price)
    expect(president.percent_of(major)).to eq(40)
  end

  it 'records the exact price per share when an insolvent railroad costs an odd total' do
    former = game.players.last
    insolvent = start_regional!(game, 'PLM', former)
    insolvent.spend(insolvent.cash - 85, game.bank)
    former.spend(former.cash, game.bank)
    game.declare_first_round_insolvency!(insolvent)
    stock_round!(game)
    cash = president.cash

    program = enable_auto_buy!(insolvent, 2)
    auto = program.auto_actions.find { |action| action.is_a?(Engine::Action::BuyShares) }

    expect(auto.bundle.share_price).to eq(67.5)
    expect(president.cash).to eq(cash - 135)
    expect(insolvent.owner).to eq(president)
  end

  it 'disables the program when the modified price is unaffordable' do
    take_treasury_shares!(game, president, major, 4)
    to_pool!(major, 2)
    other = start_major!(game, 'PLM', president)
    to_pool!(other, 1)
    stock_round!(game)
    price = major.share_price.price
    president.spend(president.cash - ((price * 2) - 1), game.bank)

    program = enable_auto_buy!(major, 7)
    disable = program.auto_actions.find { |action| action.is_a?(Engine::Action::ProgramDisable) }

    expect(disable.reason).to eq('Cannot buy LNWR from market')
    expect(president.percent_of(major)).to eq(60)
  end
end
