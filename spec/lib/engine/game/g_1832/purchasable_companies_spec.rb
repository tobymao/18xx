# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }
    let(:coal_company) { game.coal_company }
    let(:player) { game.players.first }
    let(:corporation) { game.corporation_by_id('ACL') }

    def give(company, owner)
      company.owner&.companies&.delete(company)
      company.owner = owner
      owner.companies << company
    end

    describe '#purchasable_companies in phase 2' do
      before { expect(game.phase.name).to eq('2') }

      it 'offers only the coal company while a player owns it' do
        give(coal_company, player)

        expect(game.purchasable_companies(corporation)).to eq([coal_company])
      end

      it 'offers nothing once a corporation owns the coal company' do
        give(coal_company, corporation)

        expect(game.purchasable_companies(corporation)).to be_empty
      end

      it 'offers nothing once the coal company has closed with its corporation' do
        give(coal_company, corporation)
        coal_company.close!

        expect(coal_company.owner).to be_nil
        expect(game.purchasable_companies(corporation)).to be_empty
      end
    end
  end
end
