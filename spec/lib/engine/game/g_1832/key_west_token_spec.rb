# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Step::Token do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:step) { described_class.new(game, nil) }
    let(:fecr) { game.fecr_corp }
    let(:acl) { game.corporation_by_id('ACL') }
    let(:system) { game.corporation_by_id('AMTK') }
    let(:player_a) { game.players[0] }
    let(:miami_stop) { double('stop', hex: game.miami_hex) }

    def give(player, shares)
      game.share_pool.buy_shares(player, ShareBundle.new(shares), exchange: :free)
    end

    def route_for(corporation)
      double('route', corporation: corporation)
    end

    before do
      game.phase.next! until game.phase.name == '3'
      game.send(:next_round!)
      game.instance_variable_set(:@turn, 2)
      par = game.stock_market.par_prices.find { |p| p.price == 100 }
      [fecr, acl].each do |corp|
        game.par_corporation(corp, par)
        corp.ipoed = true
        corp.floated = true
        game.bank.spend(1000, corp)
      end
      give(player_a, [fecr.presidents_share])
      give(player_a, [acl.presidents_share])
      allow(game).to receive(:miami_scores_zero?).and_return(false)
    end

    describe 'before FECR merges' do
      it 'lets only FECR place the Key West token' do
        expect(step.can_place_miami_token?(fecr)).to be(true)
        expect(step.can_place_miami_token?(acl)).to be(false)
      end
    end

    describe 'once a System absorbs FECR' do
      before do
        give(player_a, fecr.ipo_shares.reject(&:president).first(2))
        game.perform_system_formation(fecr, acl, system)
      end

      it 'lets the System place the Key West token' do
        expect(fecr).to be_closed
        expect(step.can_place_miami_token?(system)).to be(true)
      end

      it 'charges the System for the token and marks Miami' do
        cash = system.cash

        step.place_miami_token(system)

        expect(game.miami_token_placed?).to be(true)
        expect(system.cash).to eq(cash - 100)
        expect(step.can_place_miami_token?(system)).to be(false)
      end

      it 'does not let the token be placed twice' do
        step.place_miami_token(system)

        expect { step.place_miami_token(system) }.to raise_error(GameError)
      end

      it 'pays the System the Key West bonus for running to Miami' do
        step.place_miami_token(system)

        expect(game.miami_revenue(route_for(system), [miami_stop])).to eq(50)
      end

      it 'does not pay the bonus to another corporation' do
        step.place_miami_token(system)

        expect(game.miami_revenue(route_for(acl), [miami_stop])).to eq(0)
      end

      it 'is not offered once the token has been removed with the 8-train' do
        game.event_remove_key_west_token!
        game.phase.next! until game.phase.name == '8'

        expect(step.can_place_miami_token?(system)).to be(false)
      end
    end

    describe 'when FECR placed the token before it merged' do
      before do
        step.place_miami_token(fecr)
        give(player_a, fecr.ipo_shares.reject(&:president).first(2))
        game.perform_system_formation(fecr, acl, system)
      end

      it 'pays the System the bonus and not the closed FECR' do
        expect(game.miami_revenue(route_for(system), [miami_stop])).to eq(50)
        expect(game.miami_revenue(route_for(fecr), [miami_stop])).to eq(0)
      end

      it 'keeps the token on the map' do
        expect(game.miami_token_placed?).to be(true)
        expect(step.can_place_miami_token?(system)).to be(false)
      end

      it 'moves the token marker on Miami to the System' do
        expect(game.miami_hex.assigned?(system)).to be(true)
        expect(game.miami_hex.assigned?(fecr)).to be(false)
      end

      it 'logs the System as the one that loses the token when it is removed' do
        game.event_remove_key_west_token!

        expect(game.log.map(&:message)).to include("-- Event: #{system.name} loses Key West token --")
        expect(game.miami_token_placed?).to be(false)
      end
    end

    describe 'when the token holder is not the corporation acting' do
      before do
        allow(step).to receive(:current_entity).and_return(acl)
        allow(step).to receive(:can_place_token?).and_return(false)
      end

      it 'offers the token choice only to the acting corporation' do
        expect(step.actions(fecr)).not_to include('choose')
        expect(step.actions(acl)).not_to include('choose')
      end

      it 'offers the choice when the holder is acting' do
        allow(step).to receive(:current_entity).and_return(fecr)

        expect(step.actions(fecr)).to include('choose', 'pass')
      end
    end

    describe 'when a takeover absorbs FECR' do
      before do
        give(player_a, fecr.ipo_shares.reject(&:president).first(2))
        game.bank.spend(5000, acl)
        game.perform_takeover(acl, fecr)
      end

      it 'passes the Key West token rights to the buyer' do
        expect(step.can_place_miami_token?(acl)).to be(true)
      end
    end

    describe 'when FECR takes over another corporation' do
      before do
        game.bank.spend(5000, fecr)
        game.perform_takeover(fecr, acl)
      end

      it 'keeps the rights with FECR' do
        expect(step.can_place_miami_token?(fecr)).to be(true)
        expect(step.can_place_miami_token?(acl)).to be(false)
      end
    end
  end
end
