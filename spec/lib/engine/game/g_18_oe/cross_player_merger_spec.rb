# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE cross-player minor merger (§10.5)' do
  include G18OESpecHelpers

  let(:game) { new_game }

  describe 'Engine::Action::Merge price and payer' do
    it 'round-trips price and payer through to_h' do
      action = Engine::Action::Merge.new(
        game.players.first,
        corporation: game.corporation_by_id('B'),
        price: 120,
        payer: game.players.last,
      )

      restored = Engine::Action::Base.action_from_h(action.to_h, game)

      expect(restored.price).to eq(120)
      expect(restored.payer).to eq(game.players.last)
      expect(restored.corporation.id).to eq('B')
    end

    it 'omits price and payer when unset' do
      hash = Engine::Action::Merge.new(
        game.corporation_by_id('B'),
        corporation: game.corporation_by_id('LNWR'),
      ).to_h

      expect(hash).not_to have_key('price')
      expect(hash).not_to have_key('payer')
    end
  end

  describe 'merge eligibility by player and major' do
    let(:round) { stock_round!(game) }
    let(:player_a) { game.players[0] }
    let(:player_b) { game.players[1] }
    let(:lnwr) { start_major!(game, 'LNWR', player_a) }

    def prepare!
      round
      allow(game).to receive(:major_phase?).and_return(true)
      game.phase.next!
      lnwr
    end

    it 'lists another player\'s minor for the major\'s president' do
      prepare!
      minor_b = start_minor!(game, 'B', player_b, 'SP')

      expect(game.merge_minors(player_a, lnwr)).to eq([minor_b])
    end

    it 'lists only the player\'s own minors for a major they do not preside' do
      prepare!
      minor_b = start_minor!(game, 'B', player_b, 'SP')
      minor_c = start_minor!(game, 'C', player_b, 'UK')
      minor_d = start_minor!(game, 'D', player_a, 'RU')

      expect(game.merge_minors(player_b, lnwr)).to eq([minor_b, minor_c])
      expect(game.merge_minors(player_a, lnwr)).to include(minor_d)
    end

    it 'lists nothing before Train Phase 3' do
      round
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'LNWR', player_a)
      start_minor!(game, 'B', player_b, 'SP')

      expect(game.merge_minors(player_a, major)).to be_empty
    end

    it 'excludes a major that already merged this SR' do
      prepare!
      start_minor!(game, 'B', player_b, 'SP')
      round.merged_majors << lnwr

      expect(game.merge_minors(player_a, lnwr)).to be_empty
    end
  end

  describe 'merging another player\'s minor (§10.5)' do
    let(:round) { stock_round!(game) }
    let(:player_a) { game.players[0] }
    let(:player_b) { game.players[1] }
    let(:player_c) { game.players[2] }
    let(:buy_class) { Engine::Game::G18OE::Step::BuySellParShares }
    let(:lnwr) { start_major!(game, 'LNWR', player_a) }
    let(:minor_b) { start_minor!(game, 'B', player_b, 'SP') }

    before do
      round
      allow(game).to receive(:major_phase?).and_return(true)
      game.phase.next!
      lnwr
      minor_b
    end

    def merge!(actor, price, payer, minor: minor_b, major: lnwr)
      act!(round, Engine::Action::Choose.new(actor, choice: major.id))
      act!(round, Engine::Action::Merge.new(actor, corporation: minor, price: price, payer: payer))
    end

    def resolve_follow_ups!
      act!(round, Engine::Action::Pass.new(round.active_step.current_entity)) until round.active_step.is_a?(buy_class)
    end

    it 'merges immediately with the president paying' do
      a_cash = player_a.cash
      b_cash = player_b.cash
      merge!(player_a, 100, player_a)
      resolve_follow_ups!

      expect(player_a.cash).to eq(a_cash - 100)
      expect(player_b.cash).to eq(b_cash + 100)
      expect(player_b.shares_of(lnwr)).not_to be_empty
      expect(round.merged_majors).to include(lnwr)
      expect(round.players_history[player_a][minor_b].map(&:class)).to eq([Engine::Action::Merge])
      expect(round.last_to_act).to eq(player_a)
      expect(game.log.map(&:message)).to include("#{player_a.name} pays #{player_b.name} #{game.format_currency(100)}")
    end

    it 'merges immediately with the minor\'s owner paying' do
      a_cash = player_a.cash
      b_cash = player_b.cash
      pass_until!(round, player_b)
      merge!(player_b, 70, player_b)

      expect(player_b.cash).to eq(b_cash - 70)
      expect(player_a.cash).to eq(a_cash + 70)
      expect(round.merged_majors).to include(lnwr)
    end

    it 'moves no cash without a payment' do
      cash = [player_a.cash, player_b.cash]
      merge!(player_a, nil, nil)

      expect([player_a.cash, player_b.cash]).to eq(cash)
      expect(round.merged_majors).to include(lnwr)
    end

    it 'rejects bad payments without changing state' do
      act!(round, Engine::Action::Choose.new(player_a, choice: lnwr.id))
      cash = game.players.map(&:cash)
      [
        { price: player_a.cash + 1, payer: player_a },
        { price: -1, payer: player_a },
        { price: '10', payer: player_a },
        { price: 10, payer: player_c },
        { price: 10, payer: nil },
        { price: nil, payer: player_a },
      ].each do |args|
        action = Engine::Action::Merge.new(player_a, corporation: minor_b, **args)
        expect { round.process_action(action) }.to raise_error(Engine::GameError)
      end

      expect(game.players.map(&:cash)).to eq(cash)
      expect(round.merged_majors).to be_empty
      expect(minor_b.owner).to eq(player_b)
    end

    it 'rejects a second merger into the same major this SR' do
      minor_c = start_minor!(game, 'C', player_b, 'UK')
      merge!(player_a, nil, nil)
      resolve_follow_ups!

      expect(round_step(round, buy_class).can_merge?(player_a, lnwr)).to be(false)
      expect(game.merge_minors(player_a, lnwr)).not_to include(minor_c)
    end

    it 'hands the presidency to the minor\'s owner when their share exceeds the president\'s' do
      player_a.shares_of(lnwr).reject(&:president).each do |share|
        game.share_pool.transfer_shares(share.to_bundle, game.share_pool)
      end
      take_treasury_shares!(game, player_b, lnwr, 2)
      merge!(player_a, nil, nil)
      resolve_follow_ups!

      expect(lnwr.owner).to eq(player_b)
      expect(round.active_step).to be_a(buy_class)
      expect(round.players_history[player_a][minor_b].map(&:class)).to eq([Engine::Action::Merge])
      expect(round.last_to_act).to eq(player_a)
    end

    it 'merges into another player\'s national with a payment' do
      game.phase.next! until game.phase.name == '4'
      game.form_national!(lnwr)
      expect(game.merge_share(lnwr).owner).to eq(game.share_pool)
      a_cash = player_a.cash
      b_cash = player_b.cash
      merge!(player_a, 60, player_a)

      expect(player_a.cash).to eq(a_cash - 60)
      expect(player_b.cash).to eq(b_cash + 60)
      expect(minor_b.cash).to eq(0)
    end

    it 'replays a merge with price and payer from JSON' do
      hashes = []
      record = lambda do |action|
        hashes << JSON.parse(action.to_h.to_json)
        act!(round, action)
      end
      record.call(Engine::Action::Choose.new(player_a, choice: lnwr.id))
      record.call(Engine::Action::Merge.new(player_a, corporation: minor_b, price: 80, payer: player_a))

      fresh = new_game
      fresh_round = stock_round!(fresh)
      allow(fresh).to receive(:major_phase?).and_return(true)
      fresh.phase.next!
      fresh_a = fresh.players[0]
      fresh_lnwr = start_major!(fresh, 'LNWR', fresh_a)
      start_minor!(fresh, 'B', fresh.players[1], 'SP')
      hashes.each { |h| act!(fresh_round, Engine::Action::Base.action_from_h(h, fresh)) }

      expect(fresh.players.map(&:cash)).to eq(game.players.map(&:cash))
      expect(fresh.players[1].shares_of(fresh_lnwr).size).to eq(player_b.shares_of(lnwr).size)
    end
  end
end
