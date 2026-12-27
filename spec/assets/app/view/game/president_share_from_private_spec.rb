# frozen_string_literal: true

require 'spec_helper'
require 'view/game/corporation'

describe View::Game::Corporation do
  def strings(node, found = [])
    case node
    when String
      found << node
    when Array
      node.each { |part| strings(part, found) }
    end
    found
  end

  def render_card(game, corporation)
    component = described_class.new(nil, corporation: corporation, game: game)
    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
    {
      holdings: strings(component.render_holdings),
      shares: strings(component.render_shares),
    }
  end

  def buy_company(game, company)
    player = game.players.first
    company.owner = player
    player.companies << company
    game.after_buy_company(player, company, company.value)
    share = Array(game.abilities(company, :shares)).flat_map(&:shares).find(&:president)
    [player, share.corporation]
  end

  it 'shows the president share and percent to float on the 1828 card' do
    game = Engine::Game::G1828::Game.new(%w[a b c], seed: 42)
    company = game.companies.find do |c|
      Array(game.abilities(c, :shares)).flat_map(&:shares).any?(&:president)
    end
    player, corporation = buy_company(game, company)

    card = render_card(game, corporation)

    expect(card[:holdings]).to include('30% to float')
    expect(card[:shares]).to include('IPO', '7', player.name, '* 3.0')
  end

  it 'shows the president share and percent to float on the 1830 B&O card' do
    game = Engine::Game::G1830::Game.new(%w[a b c], seed: 42)
    player, corporation = buy_company(game, game.company_by_id('BO'))

    card = render_card(game, corporation)

    expect(card[:holdings]).to include('40% to float')
    expect(card[:shares]).to include('IPO', '8', player.name, '* 2.0')
  end
end
