# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1830::Game do
    context '26855' do
      it 'moves only the private company when a player buys CA from another player' do
        game = fixture_at_action(72, clear_cache: true)
        ca = game.company_by_id('CA')
        prr = game.corporation_by_id('PRR')
        prr_share = game.share_by_id('PRR_1')
        buyer = game.current_entity
        seller = ca.owner

        expect(prr_share.owner).to eq(seller)

        game.process_action(Action::BuyCompany.new(buyer, company: ca, price: buyer.cash)).maybe_raise!

        expect(ca.owner).to eq(buyer)
        expect(prr_share.owner).to eq(seller)
        expect(buyer.shares_of(prr)).not_to include(prr_share)
      end
    end
  end
end
