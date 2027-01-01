# frozen_string_literal: true

require 'spec_helper'
require 'view/game/entity_order'
require 'view/game/entity_list'

describe View::Game::EntityOrder do
  let(:game) { Engine::Game::G18OE::Game.new(%w[a b c], seed: 1) }
  let(:nodes) { [] }

  def capture(component)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    component
  end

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

  def bold_names
    component = capture(View::Game::EntityList.new(nil, game: game, round: game.round, **list_needs))
    allow(component).to receive(:setting_for).and_return(nil)
    component.render
    nodes.select { |tag, _, _| tag == :li }
      .select { |_, props, _| props[:style][:fontWeight] == 'bold' }
      .map { |_, props, _| props[:key] }
  end

  def list_needs
    order = capture(described_class.new(nil, round: game.round))
    order.render
    nodes.find { |tag, _, _| tag == View::Game::EntityList }[1].tap { nodes.clear }
  end

  it 'bolds only the current turn when a player has several turns in the order' do
    concession_round!(%w[a b a c])
    game.round.entity_index = 2

    expect(bold_names).to eq(['entity_2'])
  end

  it 'keeps the default highlighting when the order has no repeats' do
    concession_round!(%w[a b c])

    expect(bold_names).to eq(['entity_0'])
    expect(list_needs[:acting_index]).to be_nil
  end

  it 'lists the corporations in an 1893 optional train discard only once' do
    path = File.join(FIXTURES_DIR, '1893/1893_game_end_bank.json')
    round = Engine::Game.load(path, at_action: 112).maybe_raise!.round
    capture(described_class.new(nil, round: round)).render
    lists = nodes.select { |tag, _, _| tag == View::Game::EntityList }

    expect(lists.flat_map { |_, needs, _| needs[:entities].map(&:name) }.count('AGV')).to eq(1)
  end
end
