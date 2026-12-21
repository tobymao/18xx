# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'
require_relative 'route_helpers'

describe 'G18OE graph route cache' do
  include_context 'with 18OE route helpers'

  def lay_test_line!
    lay_code!('J79', 'city=revenue:20;path=a:4,b:_0;path=a:5,b:_0')
    lay_code!('K80', 'city=revenue:30,route:never;path=a:2,b:_0;path=a:3,b:_0')
    lay_code!('J81', 'town=revenue:10;path=a:0,b:_0;path=a:4,b:_0')
    lay_code!('J83', 'city=revenue:40;path=a:1,b:_0')
  end

  def station!(city, corporation)
    city.place_token(corporation, corporation.next_token, check_tokenable: false)
    game.clear_graph
  end

  before do
    lay_test_line!
    station!(c1, corp)
  end

  it 'recomputes route availability after a blocking token placement clears the graph' do
    expect(game.can_run_route?(corp)).to be(true)

    other = game.corporation_by_id('B')
    station!(c2, other)

    expect(game.can_run_route?(corp)).to be_falsey
  end

  it 'recomputes route availability after a tile change clears the graph' do
    expect(game.can_run_route?(corp)).to be(true)

    lay_code!('J79', 'city=revenue:20;path=a:4,b:_0')

    expect(game.can_run_route?(corp)).to be_falsey
  end

  it 'recomputes route availability after a pass-through token is removed and the graph clears' do
    other = game.corporation_by_id('B')
    station!(c2, other)
    expect(game.can_run_route?(corp)).to be_falsey

    cctc = give_company!(game.players.first, game.company_by_id('CCTC'))
    game.place_pass_through_token!(cctc, corp, c2)
    expect(game.can_run_route?(corp)).to be(true)
    expect(game.graph.route_info(corp)[:route_train_purchase]).to be(true)

    game.remove_private!(cctc)

    expect(game.can_run_route?(corp)).to be_falsey
  end

  it 'clears the token graph when another corporation clears its graph' do
    cctc = give_company!(game.players.first, game.company_by_id('CCTC'))
    game.place_pass_through_token!(cctc, corp, c3)

    token_graph = game.token_graph_for_entity(corp)
    expect(token_graph.connected_nodes(corp).keys).to include(town('J81'))

    other = game.corporation_by_id('B')
    c2.place_token(other, other.next_token, check_tokenable: false)
    game.clear_graph_for_entity(other)

    expect(token_graph.connected_nodes(corp).keys).not_to include(town('J81'))
  end
end
