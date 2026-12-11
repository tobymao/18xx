# frozen_string_literal: true

require 'spec_helper'

module Engine
  module Game
    module G1871
      describe 'Union Bank emergency train purchase' do
        let(:game) { Game.new(%w[Alice Bob Charlie], seed: 1) }
        let(:union_bank) { game.union_bank }
        let(:union_bank_owner) { game.players.first }
        let(:corporation) { game.mainline }
        let(:cheapest_train) { game.depot.min_depot_train }
        let(:round) { Engine::Round::Operating.new(game, [Step::BuyTrain], round_num: 1) }
        let(:step) { round.steps.find { |s| s.is_a?(Step::BuyTrain) } }

        def give_union_bank_to(player)
          union_bank_company = game.company_by_id('UB')
          union_bank_company.owner = player
          player.companies << union_bank_company
        end

        def make_union_bank_president_of(corporation)
          game.share_pool.transfer_shares(corporation.presidents_share.to_bundle, union_bank,
                                          price: 0, allow_president_change: true)
        end

        def start_buy_train_step_for(corporation)
          round.entities = [corporation]
          round.instance_variable_set(:@current_operator, corporation)
          game.instance_variable_set(:@round, round)
        end

        def give_cash(amounts)
          amounts.each { |entity, amount| entity.set_cash(amount, game.bank) }
        end

        def buy_cheapest_train
          action = Engine::Action::BuyTrain.new(corporation, train: cheapest_train, price: cheapest_train.price)
          step.process_buy_train(action)
        end

        before do
          give_union_bank_to(union_bank_owner)
          make_union_bank_president_of(corporation)
          start_buy_train_step_for(corporation)
        end

        it 'starts with the Union Bank presiding the corporation and holding no sellable shares' do
          expect(corporation.owner).to eq(union_bank)
          expect(game.acting_for_entity(corporation)).to eq(union_bank_owner)
          expect(game.liquidity(union_bank, emergency: true)).to eq(union_bank.cash)
        end

        describe '#total_emr_buying_power' do
          it 'combines the Union Bank, its corporation and the Union Bank owner' do
            give_cash(corporation => 10, union_bank => 100, union_bank_owner => 200)

            expect(game.total_emr_buying_power(union_bank_owner, corporation)).to eq(310)
          end

          it 'ignores the Union Bank for a corporation it does not preside' do
            other_corporation = game.shortline
            give_cash(union_bank => 100, union_bank_owner => 200)

            expect(game.total_emr_buying_power(union_bank_owner, other_corporation))
              .to eq(200 + other_corporation.cash)
          end
        end

        describe '#can_go_bankrupt?' do
          it 'counts the corporation cash only once' do
            give_cash(corporation => 40, union_bank => 0, union_bank_owner => 30)

            expect(game.can_go_bankrupt?(union_bank_owner, corporation)).to be(true)
          end

          it 'is false once the combined cash covers the cheapest train' do
            give_cash(corporation => 40, union_bank => 0, union_bank_owner => 40)

            expect(game.can_go_bankrupt?(union_bank_owner, corporation)).to be(false)
          end
        end

        describe '#actions' do
          it 'makes the Union Bank owner sell shares when the Union Bank cannot cover the train' do
            give_cash(corporation => 0, union_bank => 0)

            expect(step.actions(union_bank)).to eq(['sell_shares'])
            expect(step.actions(union_bank_owner)).to eq(['sell_shares'])
          end

          it 'does not make the Union Bank owner sell shares when the Union Bank can cover the train' do
            give_cash(corporation => 0, union_bank => cheapest_train.price)

            expect(step.actions(union_bank_owner)).to be_empty
          end
        end

        describe 'buying the train' do
          before { allow(game).to receive(:must_buy_train?).and_return(true) }

          it 'lets the Union Bank owner pay the whole price when the Union Bank has no cash' do
            give_cash(corporation => 0, union_bank => 0, union_bank_owner => 200)

            buy_cheapest_train

            expect(corporation.trains).to eq([cheapest_train])
            expect(union_bank_owner.cash).to eq(200 - cheapest_train.price)
            expect(game.log.map(&:message)).not_to include(a_string_starting_with('Union Bank contributes'))
          end

          it 'takes the Union Bank cash before borrowing the rest from the Union Bank owner' do
            give_cash(corporation => 0, union_bank => 30, union_bank_owner => 200)

            buy_cheapest_train

            expect(union_bank.cash).to eq(0)
            expect(union_bank_owner.cash).to eq(200 - (cheapest_train.price - 30))
            expect(game.log.map(&:message)).to include('Union Bank contributes $30')
          end
        end

        describe '#can_sell?' do
          let(:shortline_share) { game.share_pool.shares_of(game.shortline).find { |share| !share.president } }
          let(:bundle) { shortline_share.to_bundle }

          before do
            treasury_share = game.share_pool.shares_of(corporation).find { |share| !share.president }
            game.share_pool.transfer_shares(treasury_share.to_bundle, corporation, price: 0)
            corporation.ipoed = true

            game.share_pool.transfer_shares(bundle, union_bank_owner, price: 0)
            allow(game.shortline).to receive(:operated?).and_return(true)

            give_cash(corporation => 0, union_bank_owner => 0)
          end

          it 'stops the Union Bank owner selling before the corporation issues its treasury shares' do
            expect(step.can_sell?(union_bank_owner, bundle)).to be(false)
          end

          it 'lets the Union Bank owner sell once the corporation has issued its treasury shares' do
            step.instance_variable_set(:@last_share_issued_price, corporation.share_price.price)

            expect(step.can_sell?(union_bank_owner, bundle)).to be(true)
          end
        end
      end
    end
  end
end
