# frozen_string_literal: true

require './spec/spec_helper'

describe Engine::Game::G1824Cisleithania::Game do
  let(:game) { described_class.new(%w[a b]) }
  let(:train) { game.depot.trains.find { |t| t.name == '1g' } }
  let(:route) { instance_double(Engine::Route, train: train, corporation: nil, phase: game.phase) }

  def city(hex_name, revenue, hex: nil)
    hex ||= instance_double(Engine::Hex, name: hex_name, tile: instance_double(Engine::Tile, towns: []))
    allow(hex).to receive(:assigned?).with(:coal).and_return(false)
    instance_double(Engine::Part::City, type: 'city', hex: hex, route_revenue: revenue, tokened_by?: true)
  end

  it 'counts the Bukowina bonus when choosing stops' do
    vienna = city('E12', 30)
    other = city('E14', 40)
    bukowina = city('E26', 20)
    game.define_singleton_method(:revenue_stops) { |_route| [vienna, other, bukowina] }

    expect(game.compute_stops(route)).to eq([vienna, bukowina])
  end

  it 'rejects a route visiting the same revenue center twice' do
    first = city('E14', 40)
    second = city('E14', 30, hex: first.hex)
    third = city('E16', 20)
    game.define_singleton_method(:revenue_stops) { |_route| [first, second, third] }

    expect { game.compute_stops(route) }.to raise_error(Engine::GameError, /same revenue center/)
  end
end
