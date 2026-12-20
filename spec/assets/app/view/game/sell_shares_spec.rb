# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/sell_shares'

describe View::Game::SellShares do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { stock_round!(game) }
  let(:player) { round.current_entity }
  let(:major) { start_major!(game, 'LNWR', player) }
  let(:nodes) { [] }

  before do
    allow(game).to receive(:major_phase?).and_return(true)
    take_treasury_shares!(game, player, major, 3)
  end

  def sell_one!
    share = player.shares_of(major).reject(&:president).first
    act!(round, Engine::Action::SellShares.new(player, shares: [share], percent: share.percent))
  end

  def render_buttons
    component = described_class.new(nil, game: game, player: player, corporation: major)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    component.render
    nodes.select { |tag, _, _| tag == 'button.sell_share' }.map { |_, _, children| children }
  end

  it 'shows the start-of-action share value on the remaining sell buttons (§10.1)' do
    price = major.share_price.price
    sell_one!

    expect(major.share_price.price).to be < price
    amounts = render_buttons.map { |text| text[/\(([^)]+)\)/, 1] }
    expect(amounts).to contain_exactly(game.format_currency(price), game.format_currency(price * 2))
  end
end
