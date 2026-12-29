# frozen_string_literal: true

require 'spec_helper'
require_relative 'spec_helpers'

module Engine
  module Game
    module G18Africa
      describe Game do
        include G18AfricaSpecHelpers

        let(:players) { %w[a b c] }
        let(:game) { Engine::Game::G18Africa::Game.new(players, id: seed_with('MF', 'CNR', 'UR')) }
        let(:mf) { game.corporation_by_id('MF') }
        let(:cnr) { game.corporation_by_id('CNR') }
        let(:ur) { game.corporation_by_id('UR') }

        def buy_card(player, card)
          process('buy_company', player, company: card.id, price: card.value)
        end

        def put_in_pool(corporation, count)
          corporation.ipo_shares.reject(&:president).first(count).each do |share|
            share.buyable = true
            game.share_pool.transfer_shares(share.to_bundle, game.share_pool, allow_president_change: false)
          end
        end

        it 'puts 25 Bonds in the Bank' do
          expect(game.bonds_in_bank.size).to eq(25)
        end

        describe 'first stock round' do
          before { reach_first_stock_round }

          it 'only allows buying from hand and bonds' do
            expect(step.actions(current)).not_to include('choose')
            expect(step.buyable_companies(current) - current.hand).to all(have_attributes(type: :bond))
          end

          it 'starts a company with its Director certificate and pays the treasury' do
            player = current
            director = game.companies.find { |c| c.id == 'MF_0' }
            start_with_director(mf, funds: 0)

            expect(mf.floated?).to be(true)
            expect(mf.owner).to eq(player)
            expect(mf.cash).to eq(director.value)
            expect(mf.share_price.corporations).to include(mf)
          end

          it 'starts a managed company after three ordinary shares' do
            share_cards = game.companies.select { |c| c.type == :share && c.id.start_with?('MF_') }.first(3)
            player = current
            share_cards.each do |card|
              game.remove_card(card)
              player.hand << card
            end
            share_cards.first(2).each { |card| buy_card(player, card) }
            expect(mf.floated?).to be(false)

            buy_card(player, share_cards.last)
            expect(mf.floated?).to be(true)
            expect(mf.managed?).to be(true)
            expect(mf.owner).to eq(player)
          end

          it 'does not count bonds against the certificate limit' do
            player = current
            bond = game.bonds_in_bank.first
            expect { buy_card(player, bond) }.not_to(change { game.num_certs(player) })
            expect(player.companies).to include(bond)
          end
        end

        describe 'Bank Deck' do
          it 'flips the top card of the Bank Deck when a player passes after the first stock round' do
            reach_first_stock_round
            advance while game.turn == 1

            expect(game.turn).to eq(2)
            top = game.bank_deck.first
            process('pass', current)
            expect(game.bank_discard.last).to eq(top)
          end

          it 'lets a player keep buying the cards turned face up, up to three in total' do
            reach_first_stock_round
            advance while game.turn == 1
            player = current
            game.bank.spend(2000, player)
            game.bank_deck.replace(game.bank_deck.first(4))
            game.bank_discard.clear

            process('choose', player, choice: 'reveal')
            card = game.round.deck_card
            process('buy_company', player, company: card.id, price: card.value)
            expect(game.bank_cards_face_up?).to be(true)
            face_up = step.buyable_companies(player) & game.bank_deck
            expect(face_up.size).to eq(3)

            face_up.first(2).each do |next_card|
              expect(current).to eq(player)
              process('buy_company', player, company: next_card.id, price: next_card.value)
            end
            expect(current).not_to eq(player)
            expect(game.bank_deck + game.bank_discard).to eq([face_up.last])
          end

          it 'lets a player buying from the Bank Discard go on with the cards turned face up' do
            reach_first_stock_round
            advance while game.turn == 1
            player = current
            game.bank.spend(2000, player)
            game.bank_deck.replace(game.bank_deck.first(4))
            game.bank_discard.replace(game.bank_deck.shift(2))

            top = game.top_of_discard
            process('buy_company', player, company: top.id, price: top.value)
            expect(game.bank_cards_face_up?).to be(true)
            expect(current).to eq(player)

            deck_card = game.bank_deck.first
            expect(step.can_buy_company?(player, deck_card)).to be(true)
            process('buy_company', player, company: deck_card.id, price: deck_card.value)
            expect(game.bank_deck).not_to include(deck_card)
          end

          it 'shows every face-up card, even one the current player cannot buy' do
            reach_first_stock_round
            advance while game.turn == 1
            player = current
            game.bank_deck.replace(game.bank_deck.first(2))
            game.bank_discard.replace([game.bank_deck.shift])
            player.spend(player.cash, game.bank)

            hidden = game.bank_deck.first
            expect(game.bank_cards_face_up?).to be(true)
            expect(step.can_buy_company?(player, hidden)).to be(false)
            expect(game.ipo_rows).to eq([game.bank_discard.reverse, game.bank_deck])
            expect(game.ipo_row_title(2)).to eq('Bank Deck (face up)')
            expect(game.buyable_bank_owned_companies & game.ipo_rows.map(&:first)).to be_empty
          end

          it 'lists the face-up cards in the rows or among the Bank companies' do
            reach_first_stock_round
            advance while game.turn == 1
            game.bank_deck.replace(game.bank_deck.first(3))
            game.bank_discard.clear

            shown = game.ipo_rows.map(&:first) + game.buyable_bank_owned_companies
            expect(shown).to include(*game.bank_deck)
            expect(shown.size).to eq(shown.uniq.size)
          end

          it 'reshuffles the Bank Discard when the Bank Deck runs out' do
            game.bank_deck.replace(game.bank_deck.first(1))
            game.bank_discard.replace(game.companies.select { |c| c.type == :share }.last(3))
            game.flip_top_card!

            expect(game.bank_deck.size + game.bank_discard.size).to eq(4)
            expect(game.bank_discard.size).to eq(1)
          end

          it 'does not loop when only a single card is left' do
            game.bank_deck.replace(game.bank_deck.first(1))
            game.bank_discard.clear
            game.flip_top_card!

            expect(game.bank_deck.size + game.bank_discard.size).to eq(1)
          end
        end

        describe 'buying from the Bank Pool' do
          def buy_from_pool(player, corporation)
            share = game.share_pool.shares_of(corporation).first
            process('buy_shares', player, shares: [share.id], percent: 10)
          end

          before do
            reach_first_stock_round
            advance while game.turn == 1
            game.stock_market.move_left(ur)
            put_in_pool(cnr, 3)
            put_in_pool(ur, 1)
          end

          it 'allows several shares of one company at a Market Value of 61 or less' do
            player = current
            buy_from_pool(player, cnr)
            expect(current).to eq(player)
            buy_from_pool(player, cnr)
            expect(player.shares_of(cnr).size).to eq(2)
          end

          it 'does not allow shares of a second company in the same turn' do
            player = current
            buy_from_pool(player, cnr)
            expect(step.can_buy?(player, game.share_pool.shares_of(ur).first.to_bundle)).to be(false)
          end
        end

        describe 'a share resold through the Bank Pool' do
          it 'does not count again towards starting the company' do
            reach_first_stock_round
            advance while game.turn == 1
            seller, buyer = game.players.rotate(game.players.index(current))
            mf.ipo_shares.reject(&:president).first(2).each { |share| game.buy_share_from_card(seller, share) }

            bundle = game.bundles_for_corporation(seller, mf).first
            process('sell_shares', seller, shares: bundle.shares.map(&:id), percent: bundle.percent)
            process('pass', seller)
            share = game.share_pool.shares_of(mf).first
            process('buy_shares', buyer, shares: [share.id], percent: share.percent)

            expect(buyer.shares_of(mf)).to include(share)
            expect(mf.floated?).to be(false)
            expect(game.float_str(mf)).to eq('Director or 1 share')
          end
        end

        describe 'Priority Deal' do
          it 'goes to the player after the last one to buy, not to one who only sold' do
            reach_first_stock_round
            advance while game.turn == 1
            buyer, seller, other = game.players.rotate(game.players.index(current))
            game.buy_share_from_card(seller, mf.ipo_shares.reject(&:president).first)

            bond = game.bonds_in_bank.first
            process('buy_company', buyer, company: bond.id, price: bond.value)
            bundle = game.bundles_for_corporation(seller, mf).first
            process('sell_shares', seller, shares: bundle.shares.map(&:id), percent: bundle.percent)
            process('pass', seller)
            expect(game.send(:priority_deal_player)).to eq(seller)

            [other, buyer, seller, other].each { |player| process('pass', player) }

            expect(game.turn).to eq(3)
            expect(game.players.first).to eq(seller)
          end
        end

        describe "selling the Director's Certificate" do
          let(:director_share) { mf.presidents_share }
          let(:ordinary) { mf.ipo_shares.reject(&:president) }

          before do
            reach_first_stock_round
            advance while game.turn == 1
          end

          def director_bundle(player)
            game.bundles_for_corporation(player, mf).find { |b| b.presidents_share && b.percent == 20 }
          end

          it 'is exchanged with a holder of at least two shares who then holds the most' do
            seller = current
            buyer = game.players.find { |p| p != seller }
            game.buy_share_from_card(seller, director_share)
            game.buy_share_from_card(seller, ordinary[0])
            ordinary[1..3].each { |share| game.buy_share_from_card(buyer, share) }
            expect(mf.owner).to eq(seller)

            bundle = director_bundle(seller)
            expect(step.can_sell?(seller, bundle)).to be(true)
            process('sell_shares', seller, shares: bundle.shares.map(&:id), percent: 20)

            expect(mf.presidents_share.owner).to eq(buyer)
            expect(mf.owner).to eq(buyer)
            expect(buyer.num_shares_of(mf)).to eq(3)
            expect(seller.num_shares_of(mf)).to eq(1)
            expect(game.share_pool.shares_of(mf).size).to eq(2)
          end

          it 'is exchanged when only half of it is sold' do
            seller = current
            buyer = game.players.find { |p| p != seller }
            game.buy_share_from_card(seller, director_share)
            ordinary[0..1].each { |share| game.buy_share_from_card(buyer, share) }

            bundle = game.bundles_for_corporation(seller, mf).find { |b| b.presidents_share && b.percent == 10 }
            expect(step.can_sell?(seller, bundle)).to be(true)
            process('sell_shares', seller, shares: bundle.shares.map(&:id), percent: 10)

            expect(mf.owner).to eq(buyer)
            expect(buyer.num_shares_of(mf)).to eq(2)
            expect(seller.num_shares_of(mf)).to eq(1)
            expect(game.share_pool.shares_of(mf).size).to eq(1)
          end

          it 'stays with the Director when a sale leaves another holder tied with them' do
            seller = current
            buyer = game.players.find { |p| p != seller }
            game.buy_share_from_card(seller, director_share)
            game.buy_share_from_card(seller, ordinary[0])
            ordinary[1..2].each { |share| game.buy_share_from_card(buyer, share) }

            bundle = game.bundles_for_corporation(seller, mf).find { |b| !b.presidents_share && b.percent == 10 }
            process('sell_shares', seller, shares: bundle.shares.map(&:id), percent: 10)

            expect(seller.num_shares_of(mf)).to eq(buyer.num_shares_of(mf))
            expect(mf.presidents_share.owner).to eq(seller)
            expect(mf.owner).to eq(seller)
          end

          it 'cannot be sold if nobody could take it over' do
            seller = current
            buyer = game.players.find { |p| p != seller }
            game.buy_share_from_card(seller, director_share)
            game.buy_share_from_card(buyer, ordinary[0])

            expect(step.can_sell?(seller, director_bundle(seller))).to be(false)
          end
        end
      end
    end
  end
end
