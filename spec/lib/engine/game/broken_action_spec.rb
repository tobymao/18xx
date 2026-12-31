# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::Base do
  describe 'loading a game with a broken action' do
    let(:illegal_run) { { 'type' => 'run_routes', 'entity' => 'KO', 'entity_type' => 'corporation', 'routes' => [] } }
    let(:data) do
      JSON.parse(File.read("#{FIXTURES_DIR}/1889/314.json")).tap { |data| data['actions'] = data['actions'].take(89) }
    end
    let(:pass) { { 'type' => 'pass', 'entity' => 'ER', 'entity_type' => 'company', 'id' => 90 } }
    let(:game) { Engine::Game.load(data) }

    it 'stops at the last action that worked' do
      data['actions'] << illegal_run.merge('id' => 90)

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.last_processed_action).to eq(89)
    end

    it 'does not count an action whose auto action broke' do
      data['actions'] << pass.merge('auto_actions' => [illegal_run])

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.last_processed_action).to eq(89)
    end

    it 'keeps the id of an undo before the broken action' do
      data['actions'] << pass
      data['actions'] << { 'type' => 'undo', 'entity' => 'KO', 'entity_type' => 'corporation', 'id' => 91 }
      data['actions'] << illegal_run.merge('id' => 92)

      expect(game.exception).to be_a(Engine::GameError)
      expect(data['actions'].last(3).map { |action| action['id'] }).to eq([90, 91, 92])
    end

    it 'undoes only the broken action, which is still saved' do
      data['actions'] << illegal_run.merge('id' => 90)
      undone = game.process_action({ 'type' => 'undo', 'entity' => 'KO', 'entity_type' => 'corporation' })

      expect(undone.exception).to be_nil
      expect(undone.last_processed_action).to eq(89)
      expect(undone.raw_actions.last).to include('type' => 'undo', 'id' => 91)
    end
  end
end
