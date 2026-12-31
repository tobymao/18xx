# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Ardennes::Game do
  describe '18Ardennes_game_end_bank' do
    def emergency_train_actions(action)
      game = fixture_at_action(action)
      game.round.active_step.actions(game.current_entity)
    end

    it 'lets a president who owns a minor sell it to buy a train' do
      expect(emergency_train_actions(409)).to eq(%w[sell_shares buy_train sell_company])
    end

    it 'does not offer to sell a minor when the president owns none' do
      expect(emergency_train_actions(403)).to eq(%w[sell_shares buy_train])
    end

    it 'names the cheapest concession when a player cannot afford any of theirs' do
      game = fixture_at_action(331)
      player = game.players.find { |p| p.name == 'Player 1' }
      concessions = player.companies.select { |c| c.type == :concession }
      expect(concessions.to_h { |c| [c.id, game.min_concession_cost(c)] }).to eq('BY' => 300, 'NL' => 280)

      concession = game.company_by_id('NL')
      expect(game.round.active_step.bankruptcy_description(player))
        .to include("needs at least #{game.format_currency(280)} to start #{concession.name} ")
    end
  end

  describe 'minor auction' do
    it 'logs bids before players dropping out and the auction being won' do
      game = Engine::Game::G18Ardennes::Game.new(%w[Apos daveb Loki], seed: 1)
      apos = game.players.find { |p| p.name == 'Apos' }
      daveb = game.players.find { |p| p.name == 'daveb' }
      loki = game.players.find { |p| p.name == 'Loki' }
      apos.spend(apos.cash - 200, game.bank)
      daveb.spend(daveb.cash - 140, game.bank)
      loki.spend(loki.cash - 100, game.bank)
      minor = game.corporation_by_id('2')

      game.process_action(Engine::Action::Bid.new(apos, corporation: minor, price: 100)).maybe_raise!
      game.process_action(Engine::Action::Bid.new(daveb, corporation: minor, price: 140)).maybe_raise!
      game.process_action(Engine::Action::Bid.new(apos, corporation: minor, price: 145)).maybe_raise!

      messages = game.log.map(&:message)
      bid = messages.index("#{apos.name} bids #{game.format_currency(145)} for Minor 2")
      dropout = messages.index("#{daveb.name} cannot bid #{game.format_currency(150)} and is out of the auction for 2")
      win = messages.index("#{apos.name} wins the auction for Minor 2 with a bid of #{game.format_currency(145)}")
      expect(bid).to be < dropout
      expect(dropout).to be < win
    end
  end
end
