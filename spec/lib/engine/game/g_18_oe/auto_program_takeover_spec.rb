# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE auto programs after a presidency takeover' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { stock_round!(game) }
  let(:player1) { game.players[0] }
  let(:player2) { game.players[1] }
  let(:player3) { game.players[2] }
  let(:major) { setup_major!('LNWR', player1, player2) }

  before do
    allow(game).to receive(:major_phase?).and_return(true)
    game.players.each { |player| fund!(game, player, 3000) }
  end

  def setup_major!(id, president, rival)
    corporation = start_major!(game, id, president)
    shares = corporation.ipo_shares.reject(&:president)
    game.share_pool.transfer_shares(Engine::ShareBundle.new([shares[0]]), president, allow_president_change: false)
    game.share_pool.transfer_shares(Engine::ShareBundle.new(shares[1, 3]), rival, allow_president_change: false)
    game.share_pool.transfer_shares(Engine::ShareBundle.new([shares[4]]), game.share_pool,
                                    allow_president_change: false)
    corporation
  end

  def takeover!(corporation, buyer)
    share = corporation.ipo_shares.reject(&:president).first
    act!(round, Engine::Action::BuyShares.new(buyer, shares: share, percent: share.percent))
  end

  it 'turns off conditional Auto Pass when another player becomes president' do
    act!(round, Engine::Action::ProgramSharePass.new(player1))
    pass_until!(round, player2)
    takeover!(major, player2)

    expect(major.owner).to eq(player2)
    expect(game.programmed_actions[player1]).to be_empty

    pass_until!(round, player1)
    expect(round.auto_actions).to be_nil
  end

  it 'turns off Auto Buy when another player becomes president' do
    program = Engine::Action::ProgramBuyShares.new(player1, corporation: major, until_condition: 5, from_market: true)
    act!(round, program)
    pass_until!(round, player2)
    takeover!(major, player2)

    expect(major.owner).to eq(player2)
    expect(game.programmed_actions[player1]).to be_empty

    pass_until!(round, player1)
    expect(round.auto_actions).to be_nil
  end

  it 'logs why the program was turned off for the outgoing president' do
    game.instance_variable_set(:@user, player1.id)
    act!(round, Engine::Action::ProgramSharePass.new(player1))
    pass_until!(round, player2)
    takeover!(major, player2)

    expect(game.log.map(&:message)).to include(
      "-- Disabled programmed action 'Pass in Stock Round' due to " \
      "'#{player2.name} bought on corporation LNWR and is unsecure'"
    )
  end

  it 'does not turn off a program for a presidency the player never held' do
    plm = setup_major!('PLM', player2, player3)
    act!(round, Engine::Action::ProgramSharePass.new(player1))
    pass_until!(round, player3)
    takeover!(plm, player3)

    expect(plm.owner).to eq(player3)
    expect(game.programmed_actions[player1].map(&:to_s)).to eq(['Pass in Stock Round'])
  end

  it 'does not turn off unconditional Auto Pass' do
    act!(round, Engine::Action::ProgramSharePass.new(player1, unconditional: true))
    pass_until!(round, player2)
    takeover!(major, player2)

    expect(major.owner).to eq(player2)
    expect(game.programmed_actions[player1].map(&:to_s)).to eq(['Pass in Stock Round, unconditionally'])
  end

  it 'does not turn off programs for other rounds' do
    game.programmed_actions[player1] << Engine::Action::ProgramMergerPass.new(player1)
    pass_until!(round, player2)
    takeover!(major, player2)

    expect(game.programmed_actions[player1].first).to be_a(Engine::Action::ProgramMergerPass)
  end

  it 'leaves a program alone when the president sells out' do
    act!(round, Engine::Action::ProgramSharePass.new(player1))
    share = player1.shares_of(major).reject(&:president).first
    act!(round, Engine::Action::SellShares.new(player1, shares: [share], percent: share.percent))

    expect(major.owner).to eq(player2)
    expect(game.programmed_actions[player1].map(&:to_s)).to eq(['Pass in Stock Round'])
  end
end
