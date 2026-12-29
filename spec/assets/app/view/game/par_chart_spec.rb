# frozen_string_literal: true

require 'spec_helper'
require 'view/game/par_chart'

describe View::Game::ParChart do
  def strings(node, found = [])
    case node
    when String
      found << node
    when Array
      node.each { |part| strings(part, found) }
    end
    found
  end

  def render_par_choices(game, corporation)
    component = described_class.new(nil, game: game, corporation_to_par: corporation)
    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
    strings(component.render).find { |text| text.start_with?('a can par') }
  end

  it 'counts a held 1837 CL share in the par choices' do
    game = Engine::Game::G1837::Game.new(%w[a b c], seed: 1)
    player = game.players.first
    corporation = game.corporation_by_id('CL')
    game.share_pool.transfer_shares(corporation.reserved_shares.first.to_bundle, player, price: 0)
    player.set_cash(250, game.bank)
    game.instance_variable_set(:@round, game.stock_round)

    expect(player.num_shares_of(corporation)).to eq(1)
    expect(render_par_choices(game, corporation)).to eq(
      'a can par CL at 104K (3 shares), 97K (3 shares), 91K (3 shares), 85K (3 shares), ' \
      '80K (4 shares), 75K (4 shares), 70K (4 shares)'
    )
  end

  it 'caps the 1837 CL par choices at the holding limit' do
    game = Engine::Game::G1837::Game.new(%w[a b c], seed: 1)
    player = game.players.first
    corporation = game.corporation_by_id('CL')
    player.set_cash(730, game.bank)
    game.instance_variable_set(:@round, game.stock_round)

    expect(render_par_choices(game, corporation)).to eq(
      'a can par CL at 104K (6 shares), 97K (6 shares), 91K (6 shares), 85K (6 shares), ' \
      '80K (6 shares), 75K (6 shares), 70K (6 shares)'
    )
  end
end
