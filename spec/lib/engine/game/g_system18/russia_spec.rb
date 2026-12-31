# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 224_496 do
    it 'nationalizes a major with no train, no cash and no shares to issue' do
      game = fixture_at_action(207, clear_cache: true)
      gfn = game.corporation_by_id('GFN')
      gfn.trains.dup.each { |train| game.depot.reclaim_train(train) }
      gfn.set_cash(0, game.bank)

      game.process_action(Engine::Action::Pass.new(gfn)).maybe_raise!

      expect(gfn).to be_closed
      expect(game.current_entity).to eq(game.corporation_by_id('KKN'))
    end
  end
end
