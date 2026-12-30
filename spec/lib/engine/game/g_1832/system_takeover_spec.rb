# frozen_string_literal: true

require 'spec_helper'
require_relative 'system_context'

module Engine
  describe Game::G1832::Step::Merge do
    include_context 'with 1832 system helpers'

    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:grr) { game.corporation_by_id('GRR') }
    let(:round) do
      Game::G1832::Round::Merger.new(
        game, [described_class, Game::G1832::Step::SellSharesForTakeover, Engine::Step::DiscardTrain]
      )
    end
    let(:step) { round.steps.find { |s| s.is_a?(described_class) } }

    before do
      game.send(:next_round!)
      game.instance_variable_set(:@turn, 2)
      par = game.stock_market.par_prices.find { |p| p.price == 100 }
      [acl, salr, grr].each do |corp|
        game.par_corporation(corp, par)
        corp.ipoed = true
        corp.floated = true
      end
      give(player_a, [acl.presidents_share])
      give(player_b, [salr.presidents_share])
      give(player_a, salr.ipo_shares.reject(&:president).first(2))
      give(player_b, [grr.presidents_share])
      game.perform_system_formation(acl, salr, system)
      [system, grr].each do |corp|
        corp.instance_variable_set(:@operating_history, { [1, 1] => :ran })
        game.bank.spend(3000, corp)
      end
      allow(game).to receive(:corps_connected?).and_return(true)
      game.instance_variable_set(:@round, round)
    end

    describe 'a System taking part in a merger round' do
      it 'is one of the corporations that take a turn' do
        expect(round.entities).to include(system, grr)
      end

      it 'can take over a regular corporation but not form a System with it' do
        expect(step.mergeable_corporations(system)).to eq([grr])

        step.process_merge(Action::Merge.new(system, corporation: grr))

        expect(step.choices.keys).to eq(['takeover'])
      end

      it 'stays a System with its two shells after a takeover' do
        step.process_merge(Action::Merge.new(system, corporation: grr))
        step.process_choose(Action::Choose.new(system, choice: 'takeover'))

        expect(grr).to be_closed
        expect(system).not_to be_closed
        expect(game.system?(system)).to be(true)
        expect(system.system_shells).to eq(%w[ACL SALR])
      end

      it 'can be taken over by a regular corporation' do
        expect(step.mergeable_corporations(grr)).to eq([system])

        step.process_merge(Action::Merge.new(grr, corporation: system))

        expect(step.choices.keys).to eq(['takeover'])
      end

      it 'closes when a regular corporation takes it over' do
        step.process_merge(Action::Merge.new(grr, corporation: system))
        step.process_choose(Action::Choose.new(grr, choice: 'takeover'))

        expect(system).to be_closed
        expect(grr).not_to be_closed
        expect(game.system?(grr)).to be(false)
      end

      it 'cannot be merged into another System' do
        other = game.corporation_by_id('BNSF')

        expect { game.perform_system_formation(system, other, game.corporation_by_id('IC')) }
          .to raise_error(GameError, /cannot be merged into another System/)
      end
    end

    describe 'the final merger round' do
      it 'allows a merger between corporations with different presidents in an ordinary merger round' do
        expect(system.owner).not_to eq(grr.owner)
        expect(step.mergeable_corporations(system)).to eq([grr])
      end

      it 'requires one player to be president of both corporations' do
        game.saved_or_round = game.round

        expect(system.owner).not_to eq(grr.owner)
        expect(step.mergeable_corporations(system)).to be_empty
        expect(step.mergeable_corporations(grr)).to be_empty
        expect(step.actions(system)).to be_empty
      end

      it 'allows a merger when one player is president of both corporations' do
        game.saved_or_round = game.round
        grr.owner = system.owner

        expect(system.owner).to eq(grr.owner)
        expect(step.mergeable_corporations(system)).to eq([grr])
      end
    end
  end
end
