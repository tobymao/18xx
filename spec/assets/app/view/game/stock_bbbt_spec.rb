# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/round/stock'
require 'view/game/choose'
require 'view/game/train_schedule'

describe View::Game::Round::Stock do
  include G18OESpecHelpers

  let(:game) { new_game(%w[a b c]) }
  let(:player) { game.players.first }
  let(:round) { stock_round!(game) }
  let(:bbbt) { give_company!(player, game.company_by_id('BBBT')) }
  let(:regional) { start_regional!(game, 'LNWR', player) }
  let(:component) { described_class.new(nil, game: game) }
  let(:nodes) { [] }

  before do
    game.singleton_class.send(:public, :corporation_available?, :show_ipo_rows?, :hand_companies_for_stock_round)
    round
    bbbt
    regional
    round.send(:clear_cache!)
    act!(round, Engine::Action::Choose.new(player, choice: 'bbbt_repar', target: bbbt))
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
  end

  it 'renders the corporation choices while BBBT is choosing a company to re-par' do
    expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTAbility)

    expect { component.render }.not_to raise_error
    choices = nodes.select { |node| node[0] == View::Game::Choose }
    expect(choices.map { |node| node[1][:entity] }).to include(regional)
  end
end
