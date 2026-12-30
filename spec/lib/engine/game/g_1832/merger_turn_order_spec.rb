# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Round::Merger do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:player_a) { game.players[0] }
    let(:player_b) { game.players[1] }
    let(:player_c) { game.players[2] }
    let(:acl) { game.corporation_by_id('ACL') }
    let(:salr) { game.corporation_by_id('SALR') }
    let(:gmo) { game.corporation_by_id('GMO') }
    let(:sou) { game.corporation_by_id('SOU') }
    let(:possible) { { acl => [gmo], salr => [gmo], gmo => [acl], sou => [acl] } }
    let(:round) do
      Game::G1832::Round::Merger.new(game, [Game::G1832::Step::Merge, Engine::Step::DiscardTrain])
    end
    let(:step) { round.steps.find { |s| s.is_a?(Game::G1832::Step::Merge) } }

    def operate(corporation, price, owner)
      game.par_corporation(corporation, game.stock_market.par_prices.find { |p| p.price == price })
      corporation.ipoed = true
      corporation.floated = true
      corporation.owner = owner
      corporation.instance_variable_set(:@operating_history, { [1, 1] => :ran })
    end

    def start_round
      allow(step).to receive(:mergeable_corporations) { |corporation| possible.fetch(corporation, []) }
      game.instance_variable_set(:@round, round)
      round.setup
    end

    def pass(corporation)
      round.process_action(Action::Pass.new(corporation))
    end

    before do
      game.send(:next_round!)
      operate(gmo, 100, player_b)
      operate(acl, 76, player_a)
      operate(salr, 68, player_a)
      operate(sou, 90, player_c)
    end

    describe 'the order of play' do
      it 'goes by the priority of the president, not by the share price of the corporation' do
        start_round

        expect(round.current_entity).to eq(acl)
        expect(round.entities).to eq([acl, salr, gmo, sou])
      end

      it 'follows the player order, which the priority deal changes' do
        game.players.rotate!(1)
        start_round

        expect(round.current_entity).to eq(gmo)
        expect(round.entities).to eq([gmo, sou, acl, salr])
      end

      it 'offers each corporation of a player before the next player\'s' do
        possible[acl] = []
        start_round

        expect(round.current_entity).to eq(salr)
      end

      it 'skips the players with nothing to merge' do
        possible.replace(sou => [acl])
        start_round

        expect(round.current_entity).to eq(sou)
      end

      it 'is finished at once when nobody can merge' do
        possible.clear
        start_round

        expect(round).to be_finished
      end
    end

    describe 'passing' do
      before { start_round }

      it 'only skips the corporation that passed, and goes on to the same player\'s next corporation' do
        pass(acl)

        expect(round.current_entity).to eq(salr)
      end

      it 'does not offer a corporation that passed again' do
        pass(acl)
        pass(salr)

        expect(round.current_entity).to eq(gmo)
      end

      it 'goes through every player once, then finishes' do
        pass(acl)
        pass(salr)
        pass(gmo)
        pass(sou)

        expect(round).to be_finished
      end

      it 'does not go back to a player who has finished' do
        pass(acl)
        pass(salr)
        possible[acl] = [gmo]

        pass(gmo)

        expect(round.current_entity).to eq(sou)
      end
    end

    describe 'a merger' do
      before do
        allow(game).to receive(:can_afford_takeover?).and_return(true)
        allow(game).to receive(:perform_takeover)
        start_round
        round.process_action(Action::Merge.new(acl, corporation: gmo))
      end

      it 'stays with the same player while one of their corporations can still merge' do
        possible[acl] = []
        round.process_action(Action::Choose.new(acl, choice: 'takeover'))

        expect(round.current_entity).to eq(salr)
        expect(round.entities.index(salr)).to eq(round.entity_index)
      end

      it 'moves on to the next player once the player has no corporation left that can merge' do
        possible[acl] = []
        possible[salr] = []
        round.process_action(Action::Choose.new(acl, choice: 'takeover'))

        expect(round.current_entity).to eq(gmo)
      end

      it 'does not present a corporation again that took over' do
        round.process_action(Action::Choose.new(acl, choice: 'takeover'))

        expect(round.takeover_parties).to contain_exactly(acl, gmo)
        expect(step.choices).to be_empty
      end
    end
  end
end
