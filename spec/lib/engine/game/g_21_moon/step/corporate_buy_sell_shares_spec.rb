# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G21Moon::Step::CorporateBuySellShares do
  let(:game) do
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, '21Moon', '21Moon_game_end_bankrupt.json')))
    Engine::Game.load(data, at_action: 224)
  end

  it 'does not allow the Tunnel Company exchange' do
    step = game.round.active_step
    corp = game.corporation_by_id('HMQ')
    share = game.share_pool.shares_by_corporation[game.corporation_by_id('KR')].first

    expect(step.can_gain?(corp, share, exchange: true)).to be(false)
  end
end
