# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE auto programs and stock round choices' do
  include G18OESpecHelpers

  let(:game) { new_game(%w[a b c d]) }
  let(:turn) { 1 }
  let(:round) { stock_round!(game, turn: turn) }
  let(:actor) { round.current_entity }
  let(:responder) { game.players[1] }

  def enable_programs!(corporation)
    game.players.each do |player|
      act!(game, Engine::Action::ProgramBuyShares.new(player, corporation: corporation, until_condition: 2))
      act!(game, Engine::Action::ProgramSharePass.new(player))
    end
  end

  def choose!(player, choice, target = nil)
    act!(game, Engine::Action::Choose.new(player, choice: choice, target: target))
  end

  def players_with_programs
    game.players.reject { |player| game.programmed_actions[player].empty? }
  end

  it 'turns them off for the other players when a president reserves a share' do
    regional = start_regional!(game, 'LNWR', actor)
    enable_programs!(regional)

    choose!(actor, 'reserve', regional)

    expect(players_with_programs).to eq([actor])
  end

  it 'leaves an unconditional Auto Pass on' do
    regional = start_regional!(game, 'LNWR', actor)
    act!(game, Engine::Action::ProgramSharePass.new(responder, unconditional: true))

    choose!(actor, 'reserve', regional)

    expect(players_with_programs).to eq([responder])
  end

  it 'turns them off for every other player when a president reserves a share during a purchase' do
    regional = start_regional!(game, 'LNWR', responder)
    allow(game).to receive(:major_phase?).and_return(true)
    enable_programs!(regional)
    share = regional.ipo_shares.reject(&:president).first
    act!(game, Engine::Action::BuyShares.new(fund!(game, actor), shares: share, percent: share.percent))

    choose!(responder, 'reserve')

    expect(players_with_programs).to eq([responder])
    expect(round.current_entity).to eq(actor)
  end

  { 'repar' => 'repar_75', 'custody' => 'custody', 'protect' => 'protect' }.each do |mode, choice|
    it "turns them off for the other players when BBBT is used to #{mode}, but not when it is cancelled" do
      bbbt = give_company!(actor, game.company_by_id('BBBT'))
      regional = start_regional!(game, 'LNWR', actor)
      major = start_major!(game, 'PLM', actor)
      enable_programs!(regional)

      choose!(actor, "bbbt_#{mode}", bbbt)
      act!(game, Engine::Action::Pass.new(actor))
      expect(players_with_programs).to eq(game.players)

      choose!(actor, "bbbt_#{mode}", bbbt)
      choose!(actor, choice, mode == 'protect' ? major : regional)
      expect(players_with_programs).to eq([actor])
    end
  end

  context 'after the first stock round' do
    let(:turn) { 2 }

    it 'turns them off for every other player when BBBT protects a share value during a sale' do
      give_company!(responder, game.company_by_id('BBBT'))
      major = start_major!(game, 'LNWR', responder)
      allow(game).to receive(:major_phase?).and_return(true)
      take_treasury_shares!(game, actor, major, 1)
      enable_programs!(major)
      act!(game, Engine::Action::SellShares.new(actor, shares: actor.shares_of(major), percent: 10))

      choose!(responder, 'protect')

      expect(players_with_programs).to eq([responder])
    end
  end
end
