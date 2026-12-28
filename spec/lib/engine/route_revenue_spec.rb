# frozen_string_literal: true

require './spec/spec_helper'
require 'json'

module Engine
  describe Route do
    def load_run_routes(fixture, action_id)
      data = JSON.parse(File.read(File.join(FIXTURES_DIR, fixture)))
      game = Game.load(data, at_action: action_id - 1)
      expect(game.exception).to be_nil

      raw = data['actions'].find { |a| a['id'] == action_id }
      expect(raw).to include('type' => 'run_routes')
      expect(raw['routes']).not_to be_empty
      expect(raw['routes']).to all(include('revenue'))

      action = Action::Base.action_from_h(raw, game)
      game.round.routes = action.routes
      action
    end

    describe '#revenue recomputed in MRI' do
      {
        '1822CA/1.json' => 102,
        '1828Games/1828Games_game_end_bankrupt.json' => 112,
        '1837/244293.json' => 940,
        '1840/218809.json' => 123,
        '1849/27939.json' => 51,
        '1849KingdomoftheTwoSicilies/1849KingdomoftheTwoSicilies_game_end_bank.json' => 57,
        '1862/1862_game_end_bank.json' => 125,
        '1871/1871_game_end_bankrupt.json' => 101,
        '18Ardennes/18Ardennes_game_end_bank.json' => 274,
        '18Carolinas/86397.json' => 193,
        '18CZ/29247.json' => 326,
        '18FL/18FL_game_end_bank.json' => 407,
        '18GB/18GB_final_train_exports_on_last_action_of_game.json' => 164,
        '18India/18India_game_end_stock_market.json' => 97,
        '18Mag/hs_puhjabag_1762198060.json' => 24,
      }.each do |fixture, action_id|
        it "matches the stored revenue for #{fixture} action #{action_id}" do
          action = load_run_routes(fixture, action_id)

          stored = action.routes.map(&:revenue)
          action.routes.each(&:clear_cache!)

          expect(action.routes.map(&:revenue)).to eq(stored)
        end
      end
    end

    describe '#distance_str in MRI' do
      it 'calls the 1822 route_distance_str hook' do
        action = load_run_routes('1822/33845.json', 124)

        expect(action.routes.map(&:distance_str)).to all(be_a(String))
      end
    end
  end
end
