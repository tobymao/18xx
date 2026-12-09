# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1892CT::Game do
  let(:game) { described_class.new(%w[a b c], seed: 1) }

  def available_syms
    game.buyable_bank_owned_companies.map(&:sym)
  end

  def advance_to_phase(name)
    game.phase.next! until game.phase.name == name
  end

  def pass_all
    game.players.size.times { game.process_action(Engine::Action::Pass.new(game.current_entity)) }
  end

  def round_name
    game.round.class.name.split('::').last
  end

  describe 'investor privates' do
    it 'creates one investor private per corporation' do
      investors = game.companies.select { |company| game.investor?(company) }

      expect(investors.size).to eq(game.corporations.size)
      expect(investors.map { |company| game.investor_corporation(company) }).to match_array(game.corporations)
      expect(game.company_by_id('INV-ENR').name).to eq('Investor: Egyptian National Railways')
    end

    it 'starts without an owner and is not available' do
      investors = game.companies.select { |company| game.investor?(company) }

      expect(investors.map(&:owner).uniq).to eq([nil])
      expect(available_syms).not_to include(*investors.map(&:sym))
    end
  end

  describe 'regular privates' do
    it 'start in the bank pool' do
      regular = game.companies.reject { |company| game.investor?(company) }

      expect(regular.map(&:owner).uniq).to eq([game.bank])
    end

    it 'offers only yellow privates in the first stock round' do
      pass_all

      expect(game.round).to be_a(Engine::Round::Stock)
      expect(game.round.active_step.buyable_bank_owned_companies(game.current_entity).map(&:sym))
        .to match_array(%w[ATCo CTCo PhSN 2PT])
    end

    it 'makes privates available by phase colour' do
      expect(available_syms).to match_array(%w[ATCo CTCo PhSN 2PT])

      advance_to_phase('B')
      expect(available_syms).to match_array(%w[ATCo CTCo PhSN 2PT BTLC SCMC DT&E CdCS SD&O MB&S DALi 3TR])

      advance_to_phase('D')
      expect(available_syms).to include('DLEg', 'SSSC')
      expect(available_syms).not_to include('ANCo')

      advance_to_phase('G')
      expect(available_syms).to include('ANCo')
    end
  end

  describe 'round sequence' do
    it 'starts with a loan round in which players can only pass, in player order' do
      expect(game.round).to be_a(Engine::Game::G1892CT::Round::Loan)

      game.players.each do |player|
        expect(game.current_entity).to eq(player)
        expect(game.round.active_step.actions(player)).to eq(%w[pass])
        game.process_action(Engine::Action::Pass.new(player))
      end

      expect(game.round).to be_a(Engine::Round::Stock)
    end

    it 'runs two operating rounds in every phase' do
      expect(described_class::PHASES.map { |phase| phase[:operating_rounds] }.uniq).to eq([2])
    end

    it 'runs a bank round after the operating rounds, then a loan round starting with the priority deal' do
      pass_all
      company = game.company_by_id('ATCo')
      game.process_action(Engine::Action::BuyCompany.new(game.players.first, company: company, price: company.value))
      pass_all

      messages = game.log.map(&:message)
      bank_round = messages.index('-- Bank Round 1 --')
      expect(messages.index('-- Operating Round 1.2 (of 2) --')).to be < bank_round
      expect(messages[bank_round + 1]).to eq('Bank Round passes')
      expect(messages[bank_round + 2]).to eq('-- Loan Round 2 --')
      expect(game.players.first.history.map(&:round_name)).to include('BR')
      expect(round_name).to eq('Loan')
      expect(game.turn).to eq(2)
      expect(game.current_entity.name).to eq('b')
    end
  end
end
