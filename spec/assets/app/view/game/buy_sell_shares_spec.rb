# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/buy_sell_shares'

describe View::Game::BuySellShares do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { stock_round!(game) }
  let(:player) { round.current_entity }
  let(:rival) { game.players.find { |p| p != player } }
  let(:regional) { start_regional!(game, 'LNWR', player) }
  let(:nodes) { [] }

  before do
    allow(game).to receive(:major_phase?).and_return(true)
    give_company!(player, game.company_by_id('BBBT'))
    game.reserve_custodial_share!(regional, player)
    free = regional.treasury_shares.find { |share| share != game.custodial_share(regional) }
    game.share_pool.transfer_shares(Engine::ShareBundle.new(free), game.share_pool)
  end

  def buy_buttons
    component = described_class.new(nil, game: game, corporation: regional)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    component.render
    nodes.select { |tag, props, _| tag == View::Game::Button::BuyShare && props[:source] == 'Treasury' }
      .map { |_, props, _| props[:share] }
  end

  it 'offers the reserved share to the player allowed to buy it' do
    fund!(game, player)

    expect(buy_buttons).to eq([game.custodial_share(regional)])
  end

  it 'does not offer the reserved share to anyone else' do
    pass_until!(round, rival)
    fund!(game, rival)

    expect(buy_buttons).to eq([])
  end
end
