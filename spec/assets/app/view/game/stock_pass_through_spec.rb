# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/round/stock'
require 'view/game/choose'
require 'view/game/pass_button'
require 'view/game/train_schedule'

describe View::Game::Round::Stock do
  include G18OESpecHelpers

  let(:game) { new_game({ 1 => 'a', 2 => 'b', 3 => 'c' }) }
  let(:round) { stock_round!(game) }
  let(:player) { game.players[0] }
  let(:lnwr) { start_major!(game, 'LNWR', player) }
  let(:minor) { start_minor!(game, 'B', player, 'SP') }
  let(:shtc) { game.company_by_id('SHTC') }
  let(:port_city) { game.hexes.find { |hex| game.pass_through_hex?(shtc, hex) && hex.id != 'J27' }.tile.cities.first }
  let(:nodes) { [] }

  def stub_h(component)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:process_action) { |action| round.process_action(action) }
  end

  before do
    game.singleton_class.send(:public, :corporation_available?, :show_ipo_rows?, :hand_companies_for_stock_round)
    round
    allow(game).to receive(:major_phase?).and_return(true)
    game.phase.next!
    lnwr
    minor
    game.place_pass_through_token!(shtc, minor, port_city)
    act!(round, Engine::Action::Choose.new(player, choice: lnwr.id))
    act!(round, Engine::Action::Merge.new(player, corporation: minor))
  end

  describe 'a pending Star Harbor token' do
    let(:component) { described_class.new(nil, game: game, selected_corporation: nil, last_player: player) }

    before { stub_h(component) }

    it 'renders without error and offers a single Choose outside any corporation card' do
      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::MergeToken)

      expect { component.render }.not_to raise_error

      chooses = nodes.select { |node| node[0] == View::Game::Choose }
      expect(chooses.size).to eq(1)
      expect(chooses.first[1]).not_to have_key(:entity)
      expect(nodes.select { |node| node[0] == View::Game::Corporation }).to be_empty
    end

    it 'labels the choice button and the decline button' do
      choose_view = View::Game::Choose.new(nil, game: game)
      stub_h(choose_view)
      choose_view.render
      expect(nodes.select { |node| node[0] == 'button' }.map(&:last))
        .to eq(["Take the #{shtc.name} token in #{port_city.hex.name}"])

      pass_view = View::Game::PassButton.new(nil, game: game)
      stub_h(pass_view)
      pass_view.render
      expect(nodes.find { |node| node[0] == 'button#pass' }.last).to eq('Decline Token')
    end
  end
end
