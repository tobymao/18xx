# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1861::Game do
  describe 167_259 do
    it 'majors are nationalised in operating order' do
      game = fixture_at_action(582)

      # MKN should be the first to be potentially nationalised.
      corporation = game.corporation_by_id('MKN')
      expect(game.current_entity).to eq(corporation)
    end

    it 'minors are nationalised in operating order' do
      game = fixture_at_action(673)

      # Checking RSR token locations and order tells us if the minors
      # have been nationalised in the correct order.
      hexes = game.corporation_by_id('RSR').placed_tokens.map { |token| token.hex.coordinates }
      expect(hexes).to eq(%w[E1 D14 D20 K17 I19 H8 B4 E9])
    end
  end

  describe 'bank_breaks_then_final_phase' do
    it 'has no game_end_trigger before the bank breaks' do
      game = fixture_at_action(673)

      expect(game.finished).to eq(false)
      expect(game.bank.broken?).to eq(false)
      expect(game.game_end_trigger).to be_nil
      expect(game.game_end_reason).to be_nil
      expect(game.game_ending_description).to be_nil
      expect(game.instance_variable_get(:@final_turn)).to eq(nil)
    end

    it 'when the bank breaks, :bank is the game_end_trigger' do
      game = fixture_at_action(674)

      expect(game.finished).to eq(false)
      expect(game.bank.broken?).to eq(true)
      expect(game.game_end_trigger).to eq(%i[bank current_or])
      expect(game.game_end_reason).to be_nil
      expect(game.game_ending_description).to eq('Bank Broken : Game Ends at conclusion of this OR (7.2)')
      # @final_turn gets set only when timing is :one_more_full_or_set
      expect(game.instance_variable_get(:@final_turn)).to eq(nil)
    end

    it 'when phase 8 is reached, the game is extended and :bank is no longer the game_end_trigger' do
      game = fixture_at_action(675)

      expect(game.finished).to eq(false)
      expect(game.bank.broken?).to eq(true)
      expect(game.game_end_trigger).to eq(%i[final_phase one_more_full_or_set])
      expect(game.game_end_reason).to be_nil
      expect(game.game_ending_description).to eq('Final phase was reached : Game Ends at conclusion of OR 8.3')
      expect(game.instance_variable_get(:@final_turn)).to eq(8)
    end

    it '@game_end_reason is :final_phase' do
      game = fixture_at_action(780)

      expect(game.finished).to eq(true)
      expect(game.bank.broken?).to eq(true)
      expect(game.game_end_trigger).to eq(%i[final_phase one_more_full_or_set])
      expect(game.game_end_reason).to eq(:final_phase)
      expect(game.game_ending_description).to eq('Final phase was reached')
      expect(game.instance_variable_get(:@final_turn)).to eq(8)
    end
  end

  describe 'optional rules' do
    def new_game(*optional_rules)
      described_class.new(%w[a b c], seed: 1, optional_rules: optional_rules)
    end

    def move_to_operating_round(game, round_num:, turn: 7)
      game.instance_variable_set(:@turn, turn)
      game.instance_variable_set(:@operating_rounds, 2)
      game.instance_variable_set(:@round, instance_double(Engine::Round::Operating, round_num: round_num))
    end

    describe 'first_six_train_ends_game' do
      it 'ends the game on the first 6-train only when the option is on' do
        expect(new_game.game_end_check_values.keys).to eq(%i[bank final_phase])
        expect(new_game(:first_six_train_ends_game).game_end_check_values.keys).to eq(%i[bank first_six_train])
      end

      it 'finishes the current set, has a stock round, then plays one more OR when bought in the first OR' do
        game = new_game(:first_six_train_ends_game)
        move_to_operating_round(game, round_num: 1)

        game.game_end_set_final_turn!(:first_six_train, :one_more_full_or_set)

        expect(game.instance_variable_get(:@final_operating_rounds)).to eq(1)
        expect(game.instance_variable_get(:@final_turn)).to eq(8)
      end

      it 'has a stock round, then plays two more ORs when bought in the second OR' do
        game = new_game(:first_six_train_ends_game)
        move_to_operating_round(game, round_num: 2)

        game.game_end_set_final_turn!(:first_six_train, :one_more_full_or_set)

        expect(game.instance_variable_get(:@final_operating_rounds)).to eq(2)
        expect(game.instance_variable_get(:@final_turn)).to eq(8)
      end

      it 'does not move the final turn when checked again in a later OR' do
        game = new_game(:first_six_train_ends_game)
        move_to_operating_round(game, round_num: 1)
        game.game_end_set_final_turn!(:first_six_train, :one_more_full_or_set)

        move_to_operating_round(game, round_num: 2)
        game.game_end_set_final_turn!(:first_six_train, :one_more_full_or_set)

        expect(game.instance_variable_get(:@final_operating_rounds)).to eq(1)
        expect(game.instance_variable_get(:@final_turn)).to eq(8)
      end
    end

    describe 'rsr_exports_instead_of_operating' do
      def game_at_phase(name, *optional_rules)
        game = new_game(*optional_rules)
        move_to_operating_round(game, round_num: 2)
        game.phase.next! until game.phase.name == name
        game
      end

      it 'exports the next train at the end of the last OR of a set' do
        game = game_at_phase('4', :rsr_exports_instead_of_operating)
        next_train = game.depot.upcoming.first

        game.or_round_finished

        expect(game.depot.upcoming).not_to include(next_train)
      end

      it 'does not export after the first OR of a set' do
        game = game_at_phase('4', :rsr_exports_instead_of_operating)
        move_to_operating_round(game, round_num: 1)

        expect { game.or_round_finished }.not_to(change { game.depot.upcoming.size })
      end

      it 'places the RSR home token at the end of the first OR in phase 4, not before' do
        game = game_at_phase('3', :rsr_exports_instead_of_operating)
        move_to_operating_round(game, round_num: 1)
        expect { game.or_round_finished }.not_to(change { game.national.placed_tokens.size })

        game.phase.next!
        expect { game.or_round_finished }.to change { game.national.placed_tokens.size }.by(1)
      end

      it 'removes the RSR from the operating order' do
        variant_game = new_game(:rsr_exports_instead_of_operating)
        standard_game = new_game

        expect(variant_game.operating_order).not_to include(variant_game.national)
        expect(standard_game.operating_order).to include(standard_game.national)
      end

      it 'sends the cash of a nationalized corporation to the bank instead of the RSR' do
        game = new_game(:rsr_exports_instead_of_operating)
        corporation = game.corporation_by_id('MKN')
        game.bank.spend(100, corporation)

        rsr_cash = game.national.cash

        expect { game.nationalization_transfer_assets(corporation) }.to change(game.bank, :cash).by(100)
        expect(game.national.cash).to eq(rsr_cash)
      end

      it 'does not export once the RSR stops operating' do
        game = game_at_phase('8', :rsr_exports_instead_of_operating)

        expect { game.or_round_finished }.not_to(change { game.depot.upcoming.size })
      end

      it 'does not export when the option is off' do
        game = game_at_phase('4')

        expect { game.or_round_finished }.not_to(change { game.depot.upcoming.size })
      end
    end

    describe 'phase_8_train_upgrades' do
      def upgrade_prices(game)
        corporation = game.corporation_by_id('MKN')
        game.buy_train(corporation, game.depot.upcoming.find { |train| train.name == '5' }, :free)
        game.phase.next! until game.phase.name == '8'
        game.depot.depot_trains(clear: true)

        game.discountable_trains_for(corporation).map { |_, _, name, price| [name, price] }
      end

      it 'discounts the 2+2 and 5+5E when a 5-train is traded in during phase 8' do
        expect(upgrade_prices(new_game(:phase_8_train_upgrades))).to include(['2+2', 325], ['5+5E', 1225])
      end

      it 'offers no trade-ins when the option is off' do
        expect(upgrade_prices(new_game)).to be_empty
      end

      it 'only shows trade-in discounts on the trains when the option is on' do
        discounted = ->(game) { game.depot.trains.select(&:discount).map(&:name).uniq }

        expect(discounted.call(new_game)).to be_empty
        expect(discounted.call(new_game(:phase_8_train_upgrades))).to contain_exactly('8', '2+2', '5+5E')
      end
    end
  end
end
