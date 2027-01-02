# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:market) { game.stock_market }
    let(:par_price) { market.par_prices.find { |p| p.price == 100 } }
    let(:corporation) { game.corporation_by_id('CG') }
    let(:seller) { game.players[0] }
    let(:president) { game.players[1] }
    let(:bystander) { game.players[2] }

    def next_stock_round
      game.send(:next_round!)
      first_round = game.round
      game.send(:next_round!) until game.round.stock? && game.round != first_round
    end

    def one_step_above_close
      row, column = market.market.flatten.compact.find { |price| price.type == :close }.coordinates
      market.market[row - 1][column]
    end

    def buy(player, share)
      game.share_pool.buy_shares(player, ShareBundle.new([share]), exchange: :free)
    end

    def sell_and_decline_price_protection
      share = seller.shares_of(corporation).first
      game.process_action(
        Action::SellShares.new(seller, shares: [share], share_price: share.price_per_share, percent: share.percent)
      )
      game.process_action(Action::Pass.new(seller))
      game.process_action(Action::Pass.new(president))
    end

    before do
      next_stock_round
      game.par_corporation(corporation, par_price)
      corporation.ipoed = true
      buy(president, corporation.presidents_share)
      buy(seller, corporation.ipo_shares.reject(&:president).first)
      market.move(corporation, one_step_above_close.coordinates, force: true)

      game.players.each { |player| player.set_cash(0, game.bank) }
      game.bank.spend(1000, seller)
      game.bank.spend(10, president)
    end

    describe 'a corporation closing after price protection is declined in the stock round' do
      it 'returns to the next player who can act when the players in between have nothing to do' do
        sell_and_decline_price_protection

        expect(corporation).to be_closed
        expect(game.current_entity).to eq(seller)
        expect(game.round.active_step.actions(seller)).to include('pass')
      end

      it 'hands the turn to the next player when that player can act' do
        game.bank.spend(1000, bystander)

        sell_and_decline_price_protection

        expect(corporation).to be_closed
        expect(game.current_entity).to eq(bystander)
        expect(game.round.active_step.actions(bystander)).to include('pass')
      end
    end
  end
end
