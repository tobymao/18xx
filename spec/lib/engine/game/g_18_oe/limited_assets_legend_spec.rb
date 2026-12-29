# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE limited-assets map legend (§11.3.5, §11.6.2)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }

  def legend_header(game_state)
    game_state.map_legend('#000000')[1].map { |cell| cell[:text] }
  end

  def legend_rows(game_state)
    game_state.map_legend('#000000').drop(2).map { |row| row.map { |cell| cell[:text] } }
  end

  it 'swaps from track rights to limited assets when the major phase starts' do
    expect(game.show_map_legend?).to be(true)
    expect(legend_header(game)).to eq(['Track Rights Zone', 'Home Token', 'Available'])

    allow(game).to receive(:major_phase?).and_return(true)

    expect(game.show_map_legend?).to be(true)
    expect(legend_header(game)).to eq(['Limited Asset', 'Remaining'])
    expect(legend_rows(game)).to eq(
      [
        ['North Sea port authority', '8'],
        ['Mediterranean port authority', '8'],
        ['Pullmans', '10'],
      ]
    )
  end

  it 'updates port authority counts, including markers removed from play' do
    major = fund!(game, start_major!(game, 'LNWR', player), 500)
    allow(game).to receive(:major_phase?).and_return(true)
    game.buy_port_authority!(major, :north_sea)

    expect(legend_rows(game)).to eq(
      [
        ['North Sea port authority', '7'],
        ['Mediterranean port authority', '8'],
        ['Pullmans', '10'],
      ]
    )

    game.remove_corporation_port_authorities!(major)

    expect(legend_rows(game)).to eq(
      [
        ['North Sea port authority', '7'],
        ['Mediterranean port authority', '8'],
        ['Pullmans', '10'],
      ]
    )
  end

  it 'counts unowned Pullmans in the Works and Open Market' do
    expect(game.pullmans_left).to eq(10)

    minor_m = start_minor!(game, 'M', player, 'RU')
    game.event_pullmans_available!
    expect(game.pullmans_left).to eq(9)

    major = start_major!(game, 'LNWR', player)
    card = game.depot.upcoming.find { |train| game.pullman?(train) }
    game.buy_train(major, card, :free)
    expect(game.pullmans_left).to eq(8)

    game.discard_pullman!(major)
    expect(game.pullmans_left).to eq(9)
    expect(game.pullman(minor_m)).not_to be_nil
  end

  it 'uses the extended and scenario Pullman counts' do
    expect(new_game(optional_rules: [:extended_full_game]).pullmans_left).to eq(14)
    expect(new_game(klass: Engine::Game::G18OEUKFR::Game).pullmans_left).to eq(3)
    expect(new_game(klass: Engine::Game::G18OEUKPRSC::Game).pullmans_left).to eq(5)
  end

  it 'shows scenario port authority counts and omits zero-supply seas' do
    uk_fr = new_game(klass: Engine::Game::G18OEUKFR::Game)
    allow(uk_fr).to receive(:major_phase?).and_return(true)
    expect(legend_rows(uk_fr)).to eq(
      [
        ['North Sea port authority', '4'],
        ['Mediterranean port authority', '6'],
        ['Pullmans', '3'],
      ]
    )

    uk_pr_sc = new_game(%w[a b], klass: Engine::Game::G18OEUKPRSC::Game)
    allow(uk_pr_sc).to receive(:major_phase?).and_return(true)
    expect(legend_rows(uk_pr_sc)).to eq(
      [
        ['North Sea port authority', '8'],
        ['Pullmans', '5'],
      ]
    )
  end
end
