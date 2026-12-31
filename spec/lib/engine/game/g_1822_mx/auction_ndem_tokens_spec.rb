# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1822MX::Game do
  context 'home_and_ndem_auctioned_token_in_mexico_city' do
    it 'does not let a company with a token in the hex buy an NdeM token there' do
      game = fixture_at_action(1241, clear_cache: true)
      irm = game.corporation_by_id('IRM')
      mc = game.corporation_by_id('MC')
      irm.set_cash(500, game.bank)
      mc.set_cash(300, game.bank)
      city = game.city_by_id('X22-0-1')
      slot = city.tokens.index(game.ndem.tokens.find { |t| t.city == city })

      game.process_action(Engine::Action::RemoveToken.new(game.ndem, city: city, slot: slot),
                          add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Bid.new(game.ndem, price: 80), add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Bid.new(game.ndem, price: 250), add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Pass.new(game.ndem), add_auto_actions: true).maybe_raise!
      step = game.round.active_step

      expect(step.max_bid_for_token(irm.player)).to eq(300)
      expect(step.mergeable(irm.player)).to eq([mc])
      expect do
        game.process_action(Engine::Action::Merge.new(game.ndem, corporation: irm)).maybe_raise!
      end.to raise_error(Engine::GameError)
      expect(game.hex_by_id('N23').tile.cities.count { |c| c.tokened_by?(irm) }).to eq(1)
    end

    it 'does not let an unfloated company bid for or buy an NdeM token' do
      game = fixture_at_action(1241, clear_cache: true)
      irm = game.corporation_by_id('IRM')
      mc = game.corporation_by_id('MC')
      irm.set_cash(300, game.bank)
      mc.set_cash(1000, game.bank)
      allow(mc).to receive(:floated?).and_return(false)
      city = game.hex_by_id('L37').tile.cities.first
      slot = city.tokens.index(game.ndem.tokens.find { |t| t.city == city })
      step = game.round.active_step

      game.process_action(Engine::Action::RemoveToken.new(game.ndem, city: city, slot: slot),
                          add_auto_actions: true).maybe_raise!
      expect(step.max_bid_for_token(mc.player)).to eq(300)

      game.process_action(Engine::Action::Bid.new(game.ndem, price: 80), add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Bid.new(game.ndem, price: 250), add_auto_actions: true).maybe_raise!
      game.process_action(Engine::Action::Pass.new(game.ndem), add_auto_actions: true).maybe_raise!

      expect(step.mergeable(mc.player)).to eq([irm])
      expect do
        game.process_action(Engine::Action::Merge.new(game.ndem, corporation: mc)).maybe_raise!
      end.to raise_error(Engine::GameError, /MC cannot purchase a token/)
    end
  end
end
