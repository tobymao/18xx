# frozen_string_literal: true

require 'spec_helper'
require 'view/game/entity_order'
require 'view/game/entity_list'

describe View::Game::EntityOrder do
  let(:game) { Engine::Game::G18OE::Game.new(%w[a b c], seed: 1) }

  def concession_round!(owners)
    concessions = game.companies.select { |company| game.concession?(company) }.first(owners.size)
    concessions.zip(owners).each do |company, name|
      player = game.players.find { |p| p.name == name }
      company.owner = player
      player.companies << company
    end
    game.instance_variable_set(:@concessions, concessions)
    game.instance_variable_set(:@round, game.new_concession_round)
  end

  def fixture_game(path, action)
    game = Engine::Game.load(File.join(FIXTURES_DIR, path), at_action: action).maybe_raise!
    game.singleton_class.send(:public, :corporation_size)
    game
  end

  def rendered(component, tag)
    nodes = []
    allow(component).to receive(:h) { |*node| node.tap { nodes << node } }
    allow(component).to receive(:setting_for).and_return(nil)
    component.render
    nodes.select { |node| node[0] == tag }.map { |node| node[1] }
  end

  def lists
    rendered(described_class.new(nil, round: game.round), View::Game::EntityList)
  end

  def bold_indexes(needs)
    items = rendered(View::Game::EntityList.new(nil, game: game, **needs), :li)
    items.each_index.select { |index| items[index][:style][:fontWeight] == 'bold' }
  end

  def bold_entities
    lists.map { |needs| needs[:entities].values_at(*bold_indexes(needs)).map(&:name) }
  end

  it 'bolds only the current turn when a player has several turns in the order' do
    concession_round!(%w[a b a c])
    game.round.entity_index = 2

    expect(bold_indexes(lists.last)).to eq([2])
  end

  it 'keeps the default highlighting when the order has no repeats' do
    concession_round!(%w[a b c])

    expect(bold_indexes(lists.last)).to eq([0])
    expect(lists.last[:acting_index]).to be_nil
  end

  context 'with a 1870 connection run during another corporation\'s turn' do
    let(:game) { fixture_game('1870/40469 white-to-yellow price protect allowed.json', 558) }

    it 'bolds the operating corporation in the context list and the connecting one in the main list' do
      expect(bold_entities).to eq([['TP'], ['MP']])
    end
  end

  context 'with an 1893 optional train discard' do
    let(:game) { fixture_game('1893/1893_game_end_bank.json', 112) }

    it 'bolds the discarding corporation in the context list' do
      expect(bold_entities.first).to eq(['AGV'])
    end
  end

  context 'with a Rolling Stock acquisition round' do
    let(:game) { fixture_game('RollingStock/108770.json', 103) }

    it 'bolds every player who can act' do
      expect(bold_entities).to eq([['Player 3', 'Player 1']])
    end
  end
end
