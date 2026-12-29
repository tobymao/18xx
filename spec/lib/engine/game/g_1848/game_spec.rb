# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1848::Game do
  describe 101 do
    it '2nd receivership removes the next permanent and triggers phase change' do
      game = fixture_at_action(483)

      expect(game.phase.name).to eq('5')
      expect(game.depot.upcoming.count { |train| train.name == '5' }).to eq(2)
    end

    it 'records the Bank of England payout for every operating round' do
      game = fixture_at_action(483)
      history = game.boe.operating_history

      expect(history.transform_values(&:revenue)).to eq(
        [1, 1] => 0,
        [2, 1] => 0,
        [3, 1] => 100,
        [3, 2] => 140
      )
      expect(history.values.map(&:dividend_kind).uniq).to eq(['payout'])
      expect(history.values.map(&:routes).uniq).to eq([{}])
      expect(history.values.map(&:halts).uniq).to eq([{}])
      expect(history.values.map { |info| info.dividend.id - 1 }).to eq([45, 61, 125, 476])
    end

    it 'keeps the Bank of England auto action valid when the server replays it' do
      data = JSON.parse(File.read(File.join(FIXTURES_DIR, '1848/101.json')))
      action = data['actions'].find { |a| a['id'] == 61 }.except('auto_actions')

      client = Engine::Game.load(data, at_action: 60)
      client.process_action(action, add_auto_actions: true)
      submitted = client.raw_actions.last

      expect(submitted['auto_actions'].map { |auto| auto.except('created_at') }).to eq(
        [{
          'type' => 'dividend',
          'entity' => 'BOE',
          'entity_type' => 'corporation',
          'kind' => 'payout',
        }]
      )

      server = Engine::Game.load(data, at_action: 60)
      server.process_action(submitted, validate_auto_actions: true)

      expect(server.exception).to be_nil
    end
  end

  describe 270_178 do
    it 'stops at buy trains when a loan would fund a train' do
      game = fixture_at_action(530)
      sar = game.corporation_by_id('SAR')

      expect(sar.cash).to eq(0)
      expect(game.round.active_step).to be_a(Engine::Game::G1848::Step::BuyTrain)
      expect(game.round.actions_for(sar)).to include('take_loan', 'buy_train', 'pass')

      game.process_action(Engine::Action::TakeLoan.new(sar, loan: game.loans.first))
      ghan_train = game.depot.depot_trains.find { |t| t.name == '2E' }
      game.process_action(Engine::Action::BuyTrain.new(game.ghan, train: ghan_train, price: 100))

      expect(game.exception).to be_nil
      expect(sar.trains.map(&:name)).to include('2E')
    end
  end

  describe '1848_hotseat_game' do
    let(:game) { fixture_at_action(272, clear_cache: true) }
    let(:company) { game.company_by_id('P4') }

    it "accepts a train discount from the operating corporation's company" do
      expect(company.owner).to eq(game.current_entity)
      expect(game.round.actions_for(company)).to include('buy_train')
    end

    it "accepts a train discount from the president's company" do
      company.owner = game.current_entity.owner

      expect(game.round.actions_for(company)).to include('buy_train')
    end

    it "refuses a train discount from another player's company" do
      company.owner = game.players.find { |player| player != game.current_entity.owner }

      expect(game.round.actions_for(company)).not_to include('buy_train')
    end
  end
end
