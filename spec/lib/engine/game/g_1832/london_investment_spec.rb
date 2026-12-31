# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:london) { game.london_company }
    let(:par_price) { game.stock_market.par_prices.find { |p| p.price == 100 } }

    def exchange_step
      game.round.steps.find { |s| s.is_a?(Game::G1832::Step::Exchange) }
    end

    def other_player
      game.players.find { |player| player != game.current_entity }
    end

    def corporation(id)
      game.corporation_by_id(id)
    end

    def start(corporation, shares_sold)
      game.par_corporation(corporation, par_price)
      corporation.ipoed = true
      game.share_pool.buy_shares(other_player, ShareBundle.new([corporation.presidents_share]), exchange: :free)
      others = corporation.ipo_shares.reject(&:president).first(shares_sold)
      game.share_pool.buy_shares(other_player, ShareBundle.new(others), exchange: :free) unless others.empty?
    end

    def next_share(corporation)
      ShareBundle.new(corporation.ipo_shares.reject(&:president).first)
    end

    def own_london
      london.owner&.companies&.delete(london)
      london.owner = game.current_entity
      game.current_entity.companies << london
    end

    def next_stock_round
      first_round = game.round
      game.send(:next_round!) until game.round.stock? && game.round != first_round
    end

    def corporation_row_offers_exchange?(corporation)
      share = corporation.ipo_shares.reject(&:president).first
      game.round.active_step.can_gain?(game.current_entity, share, exchange: true)
    end

    before { game.send(:next_round!) }

    describe 'exchanging P4 for a share' do
      before { own_london }

      it 'is allowed for a corporation whose president\'s certificate was bought in this stock round' do
        start(corporation('CG'), 1)

        expect(exchange_step.can_exchange?(london, next_share(corporation('CG')))).to be(true)
        expect(exchange_step.can_exchange?(london)).to be(true)
      end

      it 'is refused for a corporation that was started in an earlier stock round and has not floated' do
        start(corporation('CG'), 1)
        next_stock_round
        own_london

        expect(corporation('CG')).not_to be_floated
        expect(corporation('CG')).not_to be_operated
        expect(exchange_step.can_exchange?(london, next_share(corporation('CG')))).to be(false)
        expect(exchange_step.can_exchange?(london)).to be(false)
      end

      it 'is refused when submitted for a corporation started in an earlier stock round' do
        start(corporation('CG'), 1)
        next_stock_round
        own_london
        share = next_share(corporation('CG')).shares.first

        expect do
          game.round.process_action(
            Action::BuyShares.new(london, shares: [share], share_price: share.price_per_share, percent: share.percent)
          )
        end.to raise_error(GameError)
        expect(game.p4_invested_in).to be_nil
      end

      it 'is still offered when another corporation was started in this stock round' do
        start(corporation('CG'), 1)
        next_stock_round
        own_london
        start(corporation('SALR'), 1)

        expect(exchange_step.can_exchange?(london, next_share(corporation('CG')))).to be(false)
        expect(exchange_step.can_exchange?(london, next_share(corporation('SALR')))).to be(true)
        expect(exchange_step.can_exchange?(london)).to be(true)
      end
    end

    describe 'whether P4 can invest in a corporation' do
      it 'is true for a corporation started in this stock round' do
        start(corporation('CG'), 1)

        expect(game.london_can_invest_in?(corporation('CG'))).to be(true)
      end

      it 'is false for a corporation that has not been started' do
        expect(game.london_can_invest_in?(corporation('CG'))).to be(false)
      end

      it 'is false for a corporation started in an earlier stock round' do
        start(corporation('CG'), 1)
        next_stock_round

        expect(game.london_can_invest_in?(corporation('CG'))).to be(false)
      end

      it 'is false for a corporation that has operated' do
        start(corporation('CG'), 1)
        allow(corporation('CG')).to receive(:operated?).and_return(true)

        expect(game.london_can_invest_in?(corporation('CG'))).to be(false)
      end

      it 'is false once P4 has invested in a corporation' do
        start(corporation('CG'), 1)
        start(corporation('SALR'), 1)
        game.p4_invested_in = corporation('CG')

        expect(game.london_can_invest_in?(corporation('SALR'))).to be(false)
      end
    end

    describe 'the exchange offered on a corporation in the stock round' do
      before { own_london }

      it 'is offered for a corporation started in this stock round' do
        start(corporation('CG'), 1)

        expect(corporation_row_offers_exchange?(corporation('CG'))).to be(true)
      end

      it 'is not offered for a corporation started in an earlier stock round' do
        start(corporation('CG'), 1)
        next_stock_round
        own_london

        expect(corporation_row_offers_exchange?(corporation('CG'))).to be(false)
      end

      it 'is not offered once P4 has invested in a corporation' do
        start(corporation('CG'), 1)
        start(corporation('SALR'), 1)
        game.p4_invested_in = corporation('CG')

        expect(corporation_row_offers_exchange?(corporation('SALR'))).to be(false)
      end

      it 'is not offered to a player who does not own P4' do
        start(corporation('CG'), 1)
        share = corporation('CG').ipo_shares.reject(&:president).first

        expect(game.round.active_step.can_gain?(other_player, share, exchange: true)).to be(false)
      end
    end
  end
end

module Engine
  describe Game::G1832::Game, 'P4 and the Central of Georgia from the initial auction' do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:london) { game.london_company }
    let(:cg) { game.corporation_by_id('CG') }
    let(:par_price) { game.stock_market.par_prices.find { |p| p.price == 100 } }

    def exchange_step
      game.round.steps.find { |s| s.is_a?(Game::G1832::Step::Exchange) }
    end

    def next_cg_share
      ShareBundle.new(cg.ipo_shares.reject(&:president).first)
    end

    def own_london
      london.owner&.companies&.delete(london)
      london.owner = game.current_entity
      game.current_entity.companies << london
    end

    before do
      game.par_corporation(cg, par_price)
      cg.ipoed = true
      game.share_pool.buy_shares(game.players.first, ShareBundle.new([cg.presidents_share]), exchange: :free)
      game.send(:next_round!)
      own_london
    end

    it 'can be bought with P4 in the first stock round' do
      expect(game.round).to be_stock
      expect(game.london_can_invest_in?(cg)).to be(true)
      expect(exchange_step.can_exchange?(london, next_cg_share)).to be(true)
    end

    it 'cannot be bought with P4 in a later stock round' do
      first_round = game.round
      game.send(:next_round!) until game.round.stock? && game.round != first_round
      own_london

      expect(game.london_can_invest_in?(cg)).to be(false)
      expect(exchange_step.can_exchange?(london, next_cg_share)).to be(false)
    end
  end
end
