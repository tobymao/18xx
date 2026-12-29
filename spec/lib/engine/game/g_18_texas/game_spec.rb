# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Texas::Game do
  let(:operator) { game.round.current_operator }
  let(:grrrc) { game.company_by_id('GRRRC') }
  let(:houston) { game.hex_by_id('I14').tile.cities.first }

  describe 'hs_hqrmcntr_1641188459' do
    context 'when the GRRRC owner operates in phase 2' do
      let(:game) { fixture_at_action(19) }

      it 'skips the token step' do
        expect(game.phase.name).to eq('2')
        expect(operator.owner).to eq(grrrc.owner)
        expect(game.round.active_step).to be_a(Engine::Step::BuyTrain)
      end
    end

    context 'when GRRRC has laid its tile' do
      let(:game) { fixture_at_action(39) }

      it 'offers the GRRRC token to an unconnected corporation' do
        expect(grrrc.all_abilities.map(&:type)).to eq([:token])
        expect(game.round.active_step.actions(operator)).to eq(%w[pass])
        expect(game.round.actions_for(grrrc)).to eq(%w[place_token])
      end
    end

    context 'when GRRRC has placed its token' do
      let(:game) { fixture_at_action(40) }

      it 'uses up the token ability' do
        expect(houston.tokened_by?(operator)).to be(true)
        expect(grrrc.all_abilities).to be_empty
      end
    end
  end

  describe '65394' do
    context 'when GRRRC has no open slot in Houston' do
      let(:game) { fixture_at_action(64) }

      it 'offers only the normal token actions' do
        expect(operator.owner).to eq(grrrc.owner)
        expect(houston.tokenable?(operator)).to be(false)
        expect(game.round.active_step.actions(operator)).to eq(%w[place_token pass])
        expect(game.round.actions_for(grrrc)).to be_empty
      end
    end

    context 'when Houston is upgraded by a normal tile lay' do
      let(:game) { fixture_at_action(105) }

      it 'removes only the GRRRC tile lay ability' do
        expect(grrrc.all_abilities.map(&:type)).to eq([:token])
      end
    end

    context 'when the open slot in Houston is filled by a normal token' do
      let(:game) { fixture_at_action(106) }

      it 'removes the GRRRC token ability' do
        expect(houston.tokened_by?(operator)).to be(true)
        expect(grrrc.all_abilities).to be_empty
      end
    end
  end
end
