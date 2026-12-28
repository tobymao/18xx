# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe '18OE auto-router port legs' do
  def fixture_game(path, at_action)
    data = JSON.parse(File.read(File.join(FIXTURES_DIR, path)))
    Engine::Game.load(data, at_action: at_action).maybe_raise!
  end

  def auto_routes(game, corporation, trains = game.route_trains(corporation))
    routes, = Engine::AutoRouter.new(game).path(trains, corporation)
    routes
  end

  def gap_count(route)
    route.connection_data.each_cons(2).count { |a, b| a[:right].signature != b[:left].signature }
  end

  it 'does not offer a 2+2 route whose ferry leg exceeds its city limit' do
    game = fixture_game('18OEUKPrussiaScandinaviaScenario/uk_prussia_scandinavia_4p.json', 796)
    gswr = game.corporation_by_id('GSWR')
    train = gswr.trains.find { |t| t.id == '2+2-4' }
    routes = auto_routes(game, gswr, [train])[train]

    expect(routes).not_to be_empty
    expect(routes.count { |r| gap_count(r).positive? }).to eq(0)
    expect(routes.map { |r| r.hexes.map(&:id) }).not_to include(%w[G24 I26 I20 L25])
  end

  it 'counts the ferry in the suggested route and pays 40 instead of 50' do
    game = fixture_game('18OEUKPrussiaScandinaviaScenario/uk_prussia_scandinavia_4p.json', 796)
    gswr = game.corporation_by_id('GSWR')
    train = gswr.trains.find { |t| t.id == '2+2-4' }
    routes = auto_routes(game, gswr, [train])[train]
    ferry_chain = %w[I26 I24 I22 I20]
    route = routes.find do |r|
      r.hexes.map(&:id) == %w[G24 I26 I20 J23] &&
        r.connection_hexes.any? { |c| c['hexes'] == ferry_chain }
    end

    expect(route).not_to be_nil
    expect(gap_count(route)).to eq(0)
    expect(game.sea_distance(route)).to eq(1)
    expect(route.revenue).to eq(40)
  end

  it 'does not run a 3 train through a full city after a land leg' do
    game = fixture_game('18OE/full_game_7p.json', 3522)
    sfai = game.corporation_by_id('SFAI')
    train = sfai.trains.find { |t| t.name == '3' }
    routes = auto_routes(game, sfai, [train])[train]
    blocked_route = %w[AB87 AB83 AA82 V47 Z47 Y44]

    expect(routes.count { |r| gap_count(r).positive? }).to eq(0)
    expect(routes.map { |r| r.hexes.map(&:id).sort }).not_to include(blocked_route.sort)
  end

  it 'does not combine two trains over the same land leg into an offshore port' do
    game = fixture_game('18OE/full_game_7p.json', 4622)
    lnwr = game.corporation_by_id('LNWR')
    trains = game.route_trains(lnwr)
    routes = auto_routes(game, lnwr, trains)

    expect(routes.values.flatten.count { |r| gap_count(r).positive? }).to eq(0)

    three = lnwr.trains.find { |t| t.id == '3-5' }
    two = lnwr.trains.find { |t| t.id == '2+2-27' }
    land_leg = %w[M26 M28]
    r3 = routes[three].find do |r|
      r.hexes.map(&:id).include?('B41') && r.connection_hexes.any? { |c| c['hexes'] == land_leg }
    end
    r2 = routes[two].find { |r| r.connection_hexes.any? { |c| c['hexes'] == land_leg } }

    expect(r3).not_to be_nil
    expect(r2).not_to be_nil
    expect { game.check_overlap([r3, r2]) }.to raise_error(Engine::GameError, /Route cannot reuse track on M26/)
  end

  it 'still finds a legal crossing-land-crossing route through a port' do
    game = fixture_game('18OE/full_game_7p.json', 1212)
    dsj = game.corporation_by_id('DSJ')
    train = dsj.trains.find { |t| t.id == '2+2-22' }
    routes = auto_routes(game, dsj, [train])[train]
    route = routes.find { |r| r.hexes.map(&:id) == %w[G46 I50 H47 D41] }

    expect(route).not_to be_nil
    expect(gap_count(route)).to eq(0)
    expect(route.revenue).to eq(70)
  end

  it 'still finds the legal 3 train route entering I20 by ferry and leaving from the same port side' do
    game = fixture_game('18OEUKPrussiaScandinaviaScenario/uk_prussia_scandinavia_4p.json', 796)
    gswr = game.corporation_by_id('GSWR')
    train = gswr.trains.find { |t| t.id == '3-2' }
    routes = auto_routes(game, gswr, [train])[train]
    route = routes.find do |r|
      r.hexes.map(&:id) == %w[G24 I26 I20 L25] &&
        r.connection_hexes.map { |c| c['hexes'] }.include?(%w[I26 I24 I22 I20])
    end

    expect(route).not_to be_nil
    expect(gap_count(route)).to eq(0)
    expect(game.sea_distance(route)).to eq(1)
    expect(route.revenue).to eq(50)
  end
end
