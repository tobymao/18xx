# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1841::Game do
  describe '132002' do
    it 'lets a corporation pay to become president of the merged corporation' do
      game = fixture_at_action(650, clear_cache: true)
      player = game.round.active_step.current_entity
      %w[no cash].each { |choice| game.process_action(Engine::Action::Choose.new(player, choice: choice)).maybe_raise! }

      afi = game.corporation_by_id('AFI')
      expect(game.round.active_step.current_entity).to eq(afi)
      expect(game.round.active_step.choices).to include(:pres)
      expect { game.process_action(Engine::Action::Choose.new(afi, choice: 'pres')).maybe_raise! }
        .to change(afi, :cash).by(-363)
      expect(game.corporation_by_id('ICSF').owner).to eq(afi)
    end
  end
end
