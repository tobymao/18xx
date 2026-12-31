# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:game) { Game::G1832::Game.new(%w[a b c]) }

    describe 'systems and the corporations that can merge' do
      it 'offers every unformed system for formation' do
        expect(game.available_systems.map(&:id)).to contain_exactly(*%w[AMTK BNSF IC CSX NS])
      end

      it 'only offers a system that has not been formed' do
        game.corporation_by_id('AMTK').floated = true

        expect(game.available_systems.map(&:id)).not_to include('AMTK')
      end

      it 'treats a floated system as a company that can take part in a merger' do
        system = game.corporation_by_id('AMTK')
        system.floated = true

        expect(game.merge_corporations).to include(system)
      end

      it 'does not offer a system to form another system' do
        game.corporation_by_id('AMTK').floated = true

        expect(game.can_form_system?(game.corporation_by_id('AMTK'), game.corporation_by_id('ACL'))).to be(false)
      end
    end
  end
end
