# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1847AE::Game do
    context '1847AE_game_end_bank' do
      def resell_k(game)
        k = game.company_by_id('K')
        buyer = game.current_entity
        game.process_action(Action::BuyCompany.new(buyer, company: k, price: k.min_price)).maybe_raise!
        expect(k.owner).to eq(buyer)
      end

      it 'leaves the share with the first buyer when a player buys K from them' do
        game = fixture_at_action(104, clear_cache: true)
        first_buyer = game.company_by_id('K').owner

        resell_k(game)

        expect(game.share_by_id('L_1').owner).to eq(first_buyer)
      end

      it 'does not pay L again when K is resold after its share was sold' do
        game = fixture_at_action(115, clear_cache: true)
        l = game.corporation_by_id('L')

        expect { resell_k(game) }.not_to change(l, :cash)
        expect(game.share_by_id('L_1').owner).to eq(game.share_pool)
      end
    end
  end
end
