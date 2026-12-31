# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1849::Game do
  describe '1849_game_end_bank' do
    let(:game) { fixture_at_action(action_id, clear_cache: true) }
    let(:ata) { game.corporation_by_id('ATA') }
    let!(:president) { ata.owner }

    def act(action)
      game.process_action(action).maybe_raise!
    end

    def close_with_bond(corporation)
      corporation.loans << Engine::Loan.new(0, 500)
      game.stock_market.move(corporation, [9, 0], force: true)
    end

    def pass
      act(Engine::Action::Pass.new(game.current_entity))
    end

    def expect_emergency(corporation)
      expect(game.round.active_step).to be_a(Engine::Game::G1849::Step::EmergencyMoneyRaising)
      expect(game.current_entity).to eq(corporation)
      expect(corporation).not_to be_closed
    end

    context 'when a corporation closes in an operating round' do
      let(:action_id) { 195 }

      it 'repays the bond from the treasury' do
        ata.set_cash(500, game.bank)
        close_with_bond(ata)

        expect { pass }.not_to(change(president, :cash))

        expect(ata).to be_closed
        expect(game.corporation_by_id('ATA').loans).to be_empty
      end

      it 'charges the president what the treasury cannot pay' do
        president.set_cash(400, game.bank)
        close_with_bond(ata)
        pass

        expect_emergency(ata)
        expect(game.can_go_bankrupt?(president, ata)).to be(false)
        act(Engine::Action::PayoffDebt.new(president))

        expect(ata).to be_closed
        expect(president.cash).to eq(60)
      end

      it 'lets the president sell shares, but not those of the closing corporation' do
        president.set_cash(230, game.bank)
        close_with_bond(ata)
        pass

        expect(game.sellable_bundles(president, ata)).to be_empty
        bundle = game.sellable_bundles(president, game.corporation_by_id('IFT')).first
        act(Engine::Action::SellShares.new(president, shares: bundle.shares, share_price: bundle.share_price))
        act(Engine::Action::PayoffDebt.new(president))

        expect(ata).to be_closed
        expect(president.cash).to eq(7)
      end

      it 'closes the corporation when the president cannot raise enough' do
        close_with_bond(ata)
        pass
        act(Engine::Action::Bankrupt.new(ata))

        expect(ata).to be_closed
        expect(president.cash).to eq(0)
        expect(game.round.active_step).to be_a(Engine::Game::G1849::Step::LoanChoice)
      end

      it 'does not add interest when the operating corporation closes' do
        ift = game.corporation_by_id('IFT')
        pass
        close_with_bond(ift)
        pass

        expect_emergency(ift)
        expect(ift.cash).to eq(-500)
      end

      it 'settles two closing corporations one after the other' do
        rcs = game.corporation_by_id('RCS')
        [ata, rcs].each do |corporation|
          corporation.owner.set_cash(500, game.bank)
          close_with_bond(corporation)
        end
        pass

        2.times { act(Engine::Action::PayoffDebt.new(game.current_entity.owner)) }

        expect([ata, rcs]).to all(be_closed)
        expect(game.current_entity).to eq(game.corporation_by_id('IFT'))
      end
    end

    context 'when a corporation with a bond cannot afford a train' do
      let(:action_id) { 201 }

      it 'closes without a second emergency' do
        sfa = game.corporation_by_id('SFA')
        sfa.loans << Engine::Loan.new(0, 500)
        act(Engine::Action::Bankrupt.new(sfa))

        expect(sfa).to be_closed
        expect(game.round.active_step).to be_a(Engine::Game::G1849::Step::LoanChoice)
      end
    end

    context 'when a corporation closes in a stock round' do
      let(:action_id) { 219 }

      it 'settles the bond before the next player acts' do
        president.set_cash(500, game.bank)
        close_with_bond(ata)
        pass

        expect_emergency(ata)
        act(Engine::Action::PayoffDebt.new(president))

        expect(ata).to be_closed
        expect(game.round).to be_stock
        expect(game.current_entity).to be_player
        expect(game.round.actions_for(game.current_entity)).not_to include('bankrupt')
      end

      it 'settles the bond at the end of the round without moving prices or priority again' do
        president.set_cash(500, game.bank)
        pass until game.players.one? { |player| !player.passed? }
        close_with_bond(ata)
        pass

        expect(game.round).to be_stock
        expect_emergency(ata)
        prices = game.corporations.reject { |corporation| corporation == ata }.to_h { |c| [c.id, c.share_price&.price] }
        priority = game.round.entities[game.round.entity_index]
        act(Engine::Action::PayoffDebt.new(president))

        expect(game.round).to be_operating
        expect(game.corporations.to_h { |c| [c.id, c.share_price&.price] }).to include(prices)
        expect(game.players.first).to eq(priority)
      end

      it 'gives priority to the next player still in the game when the president leaves' do
        president.set_cash(0, game.bank)
        pass until game.players.one? { |player| !player.passed? }
        close_with_bond(ata)
        pass
        order = game.round.entities.rotate(game.round.entity_index)
        act(Engine::Action::Bankrupt.new(ata))
        act(Engine::Action::Choose.new(president, choice: 'Leave game'))

        expect(game.round).to be_operating
        expect(game.players.first).to eq(order.find { |player| player != president })
      end
    end
  end
end
