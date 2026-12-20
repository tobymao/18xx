# frozen_string_literal: true

require 'spec_helper'

describe 'G18OE pass-through token loading (§11.2)' do
  let(:data) { JSON.parse(File.read(File.expand_path('test_data/cctc_national.json', __dir__))) }

  def assert_legal_prefix(game)
    bjv = game.corporation_by_id('BJV')
    dsj = game.corporation_by_id('DSJ')

    expect(game.exception).to be_nil
    expect(game.round.current_entity).to eq(dsj)
    expect(game.round.active_step).to be_a(Engine::Game::G18OE::Step::Track)
    expect(game.round.actions_for(dsj)).to include('pass')
    expect(game.round.actions_for(bjv)).not_to include('place_token')
    expect(bjv.share_price.price).to eq(70)
    expect(bjv.tokens).to be_empty
    expect(game.log.map(&:message).any? { |message| message.include?('BJV pays out') }).to be(true)
  end

  it 'loads a legal prefix ending at a national Track pass the same in default and strict mode' do
    default = Engine::Game.load(data, at_action: 642)
    strict = Engine::Game.load(data, at_action: 642, strict: true)

    assert_legal_prefix(default)
    assert_legal_prefix(strict)
  end

  it 'accepts the next action after a legal prefix ending at a national Track pass' do
    game = Engine::Game.load(data, at_action: 642)
    dsj = game.corporation_by_id('DSJ')

    game.process_action(Engine::Action::Pass.new(dsj))

    expect(game.exception).to be_nil
    expect(game.round.current_entity.id).not_to eq('BJV')
  end

  it 'rejects the recorded illegal national pass-through action in default and strict mode' do
    [false, true].each do |strict|
      game = Engine::Game.load(data, strict: strict)

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.exception.message).to include('Blocking step Lay Track cannot process action place_token at 643')
      expect(game.raw_actions.size).to eq(642)
      expect(game.corporation_by_id('BJV').tokens).to be_empty
    end
  end
end
