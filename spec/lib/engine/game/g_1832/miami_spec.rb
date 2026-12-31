# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:miami_stop) { game.miami_hex.tile.offboards.first }
    let(:other_stop) { game.hex_by_id('H16').tile.cities.first }

    def start_phase_5
      game.phase.next! until game.phase.name == '5'
      game.event_miami_pays_printed_value!
    end

    describe 'Miami first-run rule' do
      let(:round) { Struct.new(:routes).new([]) }
      let(:dividend_step) { Game::G1832::Step::Dividend.new(game, round) }
      let(:route) { Struct.new(:phase, :train, :corporation).new(game.phase, game.depot.trains.first, game.corporations.first) }
      let(:printed_value) { miami_stop.route_revenue(game.phase, route.train) }

      # What the dividend step does when a corporation's routes include Miami.
      def run_with(*stops)
        round.routes = [Struct.new(:stops).new(stops)]
        dividend_step.send(:record_miami_run!)
      end

      def next_round
        game.send(:new_operating_round)
      end

      it 'scores Miami as zero until a corporation has run there' do
        expect(game.miami_scores_zero?).to be(true)
        expect(game.miami_revenue(route, [other_stop, miami_stop])).to eq(-printed_value)
      end

      it 'is still zero after a run that does not reach Miami' do
        run_with(other_stop)
        next_round

        expect(game.miami_zero_rule_settled?).to be(false)
        expect(game.miami_scores_zero?).to be(true)
      end

      it 'stays zero for every corporation that runs there in the round it is first reached' do
        run_with(other_stop, miami_stop)

        expect(game.miami_zero_rule_settled?).to be(true)
        expect(game.miami_scores_zero?).to be(true)
        expect(game.miami_revenue(route, [other_stop, miami_stop])).to eq(-printed_value)
      end

      it 'pays its printed value from the next round on' do
        run_with(other_stop, miami_stop)
        next_round

        expect(game.miami_scores_zero?).to be(false)
        expect(game.miami_revenue(route, [other_stop, miami_stop])).to eq(0)
      end

      it 'keeps the first round even if later corporations also run there' do
        run_with(other_stop, miami_stop)
        run_with(other_stop, miami_stop)
        expect(game.miami_scores_zero?).to be(true)

        next_round
        run_with(other_stop, miami_stop)

        expect(game.miami_scores_zero?).to be(false)
      end

      describe 'with the Key West token placed' do
        let(:fecr_route) { Struct.new(:phase, :train, :corporation).new(game.phase, game.depot.trains.first, game.fecr_corp) }

        before { game.place_miami_token(game.fecr_corp) }

        it 'adds $50 for the FECR even while Miami scores $0' do
          expect(game.miami_scores_zero?).to be(true)
          expect(game.miami_revenue(fecr_route, [other_stop, miami_stop])).to eq(-printed_value + 50)
        end

        it 'adds $50 for the FECR once Miami pays its printed value' do
          run_with(other_stop, miami_stop)
          next_round

          expect(game.miami_scores_zero?).to be(false)
          expect(game.miami_revenue(fecr_route, [other_stop, miami_stop])).to eq(50)
        end

        it 'adds nothing for another corporation' do
          expect(game.miami_revenue(route, [other_stop, miami_stop])).to eq(-printed_value)
        end

        it 'adds nothing for the FECR when the route does not reach Miami' do
          expect(game.miami_revenue(fecr_route, [other_stop])).to eq(0)
        end
      end

      it 'tells the players when Miami is first reached, and only then' do
        run_with(other_stop)
        expect(game.log.map(&:message).grep(/Miami/)).to be_empty

        run_with(other_stop, miami_stop)
        run_with(other_stop, miami_stop)

        expect(game.log.map(&:message).grep(/Miami is included in a route for the first time/).size).to eq(1)
      end

      it 'stays zero for the rest of the round in which Miami was first reached when phase 5 starts' do
        run_with(other_stop, miami_stop)
        start_phase_5

        expect(game.miami_scores_zero?).to be(true)
        expect(game.miami_revenue(route, [other_stop, miami_stop])).to eq(-printed_value)

        next_round

        expect(game.miami_scores_zero?).to be(false)
      end

      it 'is triggered by the first 5-train' do
        five = game.depot.trains.find { |train| train.name == '5' }

        expect(five.events.map { |event| event['type'] }).to include('miami_pays_printed_value')
      end

      it 'tells the players when phase 5 ends the rule before Miami has been reached' do
        game.event_miami_pays_printed_value!

        expect(game.log.map(&:message).grep(/Miami is no longer worth \$0/).size).to eq(1)
      end

      it 'does not tell the players about phase 5 once Miami has been reached' do
        run_with(other_stop, miami_stop)
        game.event_miami_pays_printed_value!

        expect(game.log.map(&:message).grep(/no longer worth/)).to be_empty
      end

      it 'does not announce a first run once the rule no longer applies' do
        start_phase_5
        run_with(other_stop, miami_stop)

        expect(game.miami_scores_zero?).to be(false)
        expect(game.log.map(&:message).grep(/Miami is included in a route for the first time/)).to be_empty
      end

      it 'pays its printed value once the rule no longer applies, in a later phase' do
        start_phase_5

        expect(game.miami_scores_zero?).to be(false)
      end
    end

    describe 'Miami on the map' do
      let(:round) { Struct.new(:routes).new([]) }
      let(:dividend_step) { Game::G1832::Step::Dividend.new(game, round) }
      let(:train) { game.depot.trains.first }
      let(:printed) { [{ yellow: 20, brown: 30, gray: 50 }] }
      def shown
        game.miami_hex.tile.revenue_to_render
      end

      def run_with(*stops)
        round.routes = [Struct.new(:stops).new(stops)]
        dividend_step.send(:record_miami_run!)
      end

      def next_round
        game.send(:new_operating_round)
      end

      it 'shows $0 for what Miami scores in the current phase, and the printed values for the rest' do
        expect(shown).to eq([{ yellow: 0, brown: 30, gray: 50 }])
      end

      it 'keeps showing $0 through the round Miami is first reached, then shows what it pays' do
        run_with(other_stop, miami_stop)
        expect(shown).to eq([{ yellow: 0, brown: 30, gray: 50 }])

        next_round

        expect(shown).to eq(printed)
      end

      it 'shows what it pays from the stock round after the round Miami is first reached' do
        run_with(other_stop, miami_stop)

        game.send(:new_stock_round)

        expect(shown).to eq(printed)
      end

      it 'shows the $0 on the box for phase 5 when Miami is reached and the first 5-train is bought in the same round' do
        run_with(other_stop, miami_stop)
        start_phase_5

        expect(shown).to eq([{ yellow: 20, brown: 0, gray: 50 }])
      end

      it 'shows what it pays as soon as the first 5-train is bought if Miami was never reached' do
        start_phase_5

        expect(shown).to eq(printed)
      end

      it 'leaves the revenue Miami pays alone' do
        expect(miami_stop.route_revenue(game.phase, train)).to eq(20)

        start_phase_5

        expect(miami_stop.route_revenue(game.phase, train)).to eq(30)
      end
    end

    describe 'Key West token availability' do
      let(:round) { Struct.new(:routes).new([]) }
      let(:token_step) { Game::G1832::Step::Token.new(game, round) }
      let(:fecr) { game.fecr_corp }
      let(:cost) { token_step.miami_token_ability(fecr).cost }

      before { game.phase.next! until game.phase.status.include?('can_place_miami_token') }

      def fund(corporation, amount)
        corporation.spend(corporation.cash, game.bank) if corporation.cash.positive?
        game.bank.spend(amount, corporation) if amount.positive?
      end

      it 'is offered to the FECR when it can afford the token' do
        fund(fecr, cost)

        expect(token_step.can_place_miami_token?(fecr)).to be(true)
      end

      it 'is not offered to the FECR when it cannot afford the token' do
        fund(fecr, cost - 1)

        expect(token_step.can_place_miami_token?(fecr)).to be(false)
      end

      it 'is not offered to another corporation' do
        other = game.corporations.find { |c| c != fecr }
        fund(other, cost)

        expect(token_step.can_place_miami_token?(other)).to be(false)
      end

      describe 'placing it' do
        let(:choose) { Action::Choose.new(fecr, choice: 'keywest') }

        before { fund(fecr, cost) }

        it 'takes the cost from the FECR and assigns the token to Miami' do
          expect { token_step.process_choose(choose) }.to change(fecr, :cash).by(-cost)

          expect(game.miami_token_placed?).to be(true)
          expect(token_step.can_place_miami_token?(fecr)).to be(false)
        end

        it 'logs the hex the token was placed on' do
          token_step.process_choose(choose)

          expect(game.log.map(&:message))
            .to include("#{fecr.name} places the Key West token on #{game.miami_hex.name} for #{game.format_currency(cost)}")
        end
      end
    end
  end
end
