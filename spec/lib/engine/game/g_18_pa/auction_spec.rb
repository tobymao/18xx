# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18PA::Game do
    let(:game) { described_class.new(%w[A B C], id: 1) }
    let(:players) { game.players.dup }

    def act(type, **args)
      game.process_action(type.new(game.current_entity, **args)).maybe_raise!
    end

    it 'allows a zero bid to win an open choice, then starts the next auction after the winner' do
      first, second, = players
      act(Action::Bid, price: 0)
      2.times { act(Action::Pass) }
      expect(game.round.active_step.choices.keys).to include('P1', 'P5')

      expect { act(Action::Choose, choice: 'P5') }.to change(first, :cash).by(-110)
      expect(game.company_by_id('P5').owner).to eq(first)
      expect(game.current_entity).to eq(second)
    end

    it 'lets a player who passed before bidding reenter, but skips players who pass during bidding' do
      first, second, = players
      act(Action::Pass)
      act(Action::Bid, price: 5)
      act(Action::Pass)
      expect(game.current_entity).to eq(first)
      act(Action::Bid, price: 10)
      expect(game.current_entity).to eq(second)
      act(Action::Bid, price: 15)
      expect(game.current_entity).to eq(first)
      act(Action::Pass)
      expect { act(Action::Choose, choice: 'P1') }.to change(second, :cash).by(-125)
    end

    it 'preserves cash ties when assigning stock-round priority after the auction' do
      first, second, third = players
      act(Action::Bid, price: 0)
      2.times { act(Action::Pass) }
      act(Action::Choose, choice: 'P1')
      3.times { act(Action::Pass) }

      expect(game.round).to be_stock
      expect(game.players).to eq([second, third, first])
      expect(game.current_entity).to eq(second)
    end

    it 'lets each player buy at most one unsold private per stock turn at face value' do
      first, second, = players
      3.times { act(Action::Pass) }
      expect(game.round).to be_stock
      company = game.company_by_id('P9')
      expect { act(Action::BuyCompany, company: company, price: 105) }.to raise_error(GameError, /face value/)

      expect { act(Action::BuyCompany, company: company, price: 110) }.to change(first, :cash).by(-110)
      expect(game.minor_for(company).owner).to eq(first)
      act(Action::Pass) if game.current_entity == first
      expect(game.current_entity).to eq(second)
    end
  end
end
