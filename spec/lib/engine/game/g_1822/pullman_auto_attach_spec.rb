# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe 'attaching the Pullman automatically in the 1822 family' do
    def fixture_data(fixture)
      JSON.parse(File.read("#{FIXTURES_DIR}/#{fixture}.json"))
    end

    def submit(fixture, action_id)
      data = fixture_data(fixture)
      game = Engine::Game.load(data, at_action: action_id - 1)
      action = data['actions'].find { |a| a['id'] == action_id }
      game.process_action(action, add_auto_actions: true).maybe_raise!
    end

    def auto_choices(game)
      game.raw_actions.last.fetch('auto_actions', []).select { |action| action['type'] == 'choose' }
    end

    {
      '1822 with one train' => ['1822/33845', 1086, 'CR', %w[3+ P+]],
      '1822MX with one train' => ['1822MX/123055', 433, '22', %w[2+ P+]],
      '1822PNW with one train' => ['1822PNW/273208', 682, '6', %w[2+ P+]],
    }.each do |description, (fixture, action_id, entity, trains)|
      it "attaches it in #{description}" do
        game = submit(fixture, action_id)

        expect(auto_choices(game).map { |action| action.slice('entity', 'choice') })
          .to eq([{ 'entity' => entity, 'choice' => '0' }])
        expect(game.round.active_step).to be_a(Game::G1822::Step::Route)
        expect(game.round.active_step.actions(game.current_entity)).to eq(%w[run_routes])
        expect(game.current_entity.trains.map(&:name)).to eq(trains)
      end
    end

    {
      '1822 with two trains' => ['1822/33845', 1072, %w[3 4 P+]],
      '1822CA, where it costs the train its grain and port bonuses' => ['1822CA/5', 1279, %w[LP 5 P]],
      '1822Africa, where the train could be the safari train instead' =>
        ['1822Africa/1822Africa_game_end_both', 160, %w[2 P+ S]],
    }.each do |description, (fixture, action_id, trains)|
      it "leaves the choice to the player in #{description}" do
        game = submit(fixture, action_id)

        expect(auto_choices(game)).to be_empty
        expect(game.round.active_step.actions(game.current_entity)).to include('choose')
        expect(game.current_entity.trains.map(&:name)).to eq(trains)
      end
    end

    it 'sends the server the same attachment that it works out itself' do
      action = submit('1822/33845', 1086).raw_actions.last
      game = Engine::Game.load(fixture_data('1822/33845'), at_action: 1085)
      game.process_action(action, validate_auto_actions: true).maybe_raise!

      expect(auto_choices(game).size).to eq(1)
    end

    it 'keeps the attachment when the game is loaded again and removes it after the run' do
      game = submit('1822/33845', 1086)
      reloaded = game.clone(game.raw_actions)
      expect(reloaded.current_entity.trains.map(&:name)).to eq(%w[3+ P+])

      run = fixture_data('1822/33845')['actions'].find { |a| a['id'] > 1086 && a['type'] == 'run_routes' }
      corporation = reloaded.current_entity
      reloaded.process_action(run).maybe_raise!

      expect(corporation.trains.map(&:name)).to eq(%w[3 P+])
    end

    it 'does not attach it through a chat message, which would survive an undo' do
      game = Engine::Game.load(fixture_data('1822/33845'), at_action: 1086)
      game.process_action(Action::Message.new(game.players.first, message: 'hi'), add_auto_actions: true).maybe_raise!

      expect(auto_choices(game)).to be_empty
      expect(game.round.active_step.actions(game.current_entity)).to include('choose')

      undone = game.process_action(Action::Undo.new(game.current_entity)).maybe_raise!
      expect(undone.round.active_step).not_to be_a(Game::G1822::Step::Route)
    end

    it 'undoes the attachment along with the action before it' do
      game = submit('1822/33845', 1086)
      undone = game.process_action(Action::Undo.new(game.current_entity)).maybe_raise!

      expect(undone.corporation_by_id('CR').trains.map(&:name)).to eq(%w[3 P+])
      expect(undone.round.active_step).not_to be_a(Game::G1822::Step::Route)
    end
  end
end
