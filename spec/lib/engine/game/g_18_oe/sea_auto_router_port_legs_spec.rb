# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe '18OE auto-router port legs' do
  def fixture_game(path, at_action)
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, path)))
    Engine::Game.load(data, at_action: at_action).maybe_raise!
  end

  def auto_routes(game, corporation, train)
    Engine::AutoRouter.new(game).path([train], corporation).first[train]
  end

  def gap_count(route)
    route.connection_data.each_cons(2).count { |a, b| a[:right].signature != b[:left].signature }
  end

  it 'does not offer a 2+2 route whose ferry leg exceeds its city limit' do
    game = fixture_game('18OEUKPrussiaScandinaviaScenario/uk_prussia_scandinavia_4p.json', 796)
    gswr = game.corporation_by_id('GSWR')
    train = gswr.trains.find { |t| t.id == '2+2-4' }
    routes = auto_routes(game, gswr, train)

    expect(routes).not_to be_empty
    expect(routes.count { |r| gap_count(r).positive? }).to eq(0)
    expect(routes.map { |r| r.hexes.map(&:id) }).not_to include(%w[G24 I26 I20 L25])
  end

  it 'does not run a 3 train through a full city after a land leg' do
    game = fixture_game('18OE/full_game_7p.json', 3522)
    sfai = game.corporation_by_id('SFAI')
    train = sfai.trains.find { |t| t.name == '3' }
    routes = auto_routes(game, sfai, train)
    blocked_route = %w[AB87 AB83 AA82 V47 Z47 Y44]

    expect(routes.count { |r| gap_count(r).positive? }).to eq(0)
    expect(routes.map { |r| r.hexes.map(&:id).sort }).not_to include(blocked_route.sort)
  end

  it 'still finds a legal crossing-land-crossing route through a port' do
    game = fixture_game('18OE/full_game_7p.json', 1212)
    dsj = game.corporation_by_id('DSJ')
    train = dsj.trains.find { |t| t.id == '2+2-22' }
    routes = auto_routes(game, dsj, train)
    route = routes.find { |r| r.hexes.map(&:id) == %w[G46 I50 H47 D41] }

    expect(route).not_to be_nil
    expect(gap_count(route)).to eq(0)
    expect(route.revenue).to eq(70)
  end
end
