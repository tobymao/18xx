# frozen_string_literal: true

require_relative 'helpers'

describe 'G1833NE company closing' do
  include G1833NESpecHelpers

  let(:game) { new_game }
  let(:corporation) { game.corporation_by_id('CV') }
  let(:player) { game.players.first }

  def give(company_id, owner)
    company = game.company_by_id(company_id)
    company.owner = owner
    owner.companies << company
    company
  end

  describe 'phase III' do
    it 'closes player companies and P1-P2, and stops revenue for the rest' do
      player_company = give('P3', player)
      early_companies = %w[P1 P2].map { |id| give(id, corporation) }
      late_companies = %w[P4 P5 P6].map { |id| give(id, corporation) }

      game.event_close_player_companies!

      expect(player_company).to be_closed
      expect(early_companies).to all(be_closed)
      expect(late_companies).to all(have_attributes(closed?: false, owner: corporation, revenue: 0))
    end

    it 'does not fail to remove the Lowell Merchants ability after P2 closes' do
      give('P2', corporation)
      game.activate_lowell_merchants_company!

      game.event_close_player_companies!

      expect { game.remove_lowell_merchants_ability! }.not_to raise_error
      expect(game.lowell_merchants_company_activated).to be(false)
    end
  end

  describe 'phase IV' do
    it 'closes every remaining company except P6' do
      closing_companies = %w[P3 P4 P5].map { |id| give(id, corporation) }
      dh_company = give('P6', corporation)

      game.event_close_player_companies!
      game.event_close_companies!

      expect(closing_companies).to all(be_closed)
      expect(dh_company).to have_attributes(closed?: false, owner: corporation)
    end
  end
end
