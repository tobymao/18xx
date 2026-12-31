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

    it 'reports the first auto action that broke' do
      data['actions'] << pass.merge('auto_actions' => [illegal_run, illegal_run.merge('type' => 'pass')])

      expect(game.broken_action).to be_a(Engine::Action::RunRoutes)
    end

    it 'keeps the broken action when asked for a later one' do
      data['actions'] << illegal_run.merge('id' => 90) << illegal_run.merge('id' => 91)
      game = Engine::Game.load(data, at_action: 90)

      expect { game.process_to_action(91) }.not_to(change { [game.broken_action.id, game.exception] })
    end

    def expect_undo_to_remove_only(broken_action)
      data['actions'] << broken_action.merge('id' => 90)
      expect(game.exception).not_to be_nil
      undone = game.process_action({ 'type' => 'undo', 'entity' => 'KO', 'entity_type' => 'corporation' })

      expect(undone.exception).to be_nil
      expect(undone.last_processed_action).to eq(89)
      expect(undone.raw_actions.last).to include('type' => 'undo', 'id' => 91)
    end

    it 'undoes only the broken action, which is still saved' do
      expect_undo_to_remove_only(illegal_run)
    end

    it 'undoes only the broken action when it cannot be read' do
      expect_undo_to_remove_only(
        'type' => 'buy_train', 'entity' => 'KO', 'entity_type' => 'corporation', 'train' => 'missing-0', 'price' => 1
      )
    end

    it 'undoes only the broken action when two of its auto actions broke' do
      expect_undo_to_remove_only(pass.merge('auto_actions' => [illegal_run, illegal_run]))
    end
  end
end
