# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE unstarted railroad shares (§9.2)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { enter_round!(game, game.stock_round) }
  let(:player) { round.current_entity }
  let(:regional) { game.corporation_by_id('GSWR') }

  before do
    start_regional!(game, 'LNWR', player)
    allow(game).to receive(:major_phase?).and_return(true)
    fund!(game, player)
  end

  def buy!(share)
    act!(round, Engine::Action::BuyShares.new(player, shares: share, percent: share.percent))
  end

  it 'rejects buying a secondary share of an unstarted regional' do
    share = regional.ipo_shares.find { |s| !s.president }
    cash = player.cash

    expect { buy!(share) }.to raise_error(Engine::GameError, /Cannot buy a share of GSWR/)

    expect(player.cash).to eq(cash)
    expect(player.shares_of(regional)).to be_empty
    expect(regional.ipoed).to be(false)
    expect(regional.par_price).to be_nil
  end

  it 'rejects buying the presidential share of an unstarted regional' do
    cash = player.cash

    expect { buy!(regional.presidents_share) }.to raise_error(Engine::GameError, /Cannot buy a share of GSWR/)

    expect(player.cash).to eq(cash)
    expect(player.shares_of(regional)).to be_empty
    expect(regional.ipoed).to be(false)
  end

  it 'rejects buying the charter of an unstarted minor' do
    minor = game.corporation_by_id('A')
    cash = player.cash

    expect { buy!(minor.presidents_share) }.to raise_error(Engine::GameError, /Cannot buy a share of A/)

    expect(player.cash).to eq(cash)
    expect(player.shares_of(minor)).to be_empty
    expect(minor.ipoed).to be(false)
  end
end
