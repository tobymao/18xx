# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE par prices section (§2.2.5, §9.2, §9.3, §10.7)' do
  include G18OESpecHelpers

  let(:game) { new_game }

  def corporations_at(game, price, type)
    row = game.market_par_rows[type == :par ? 0 : 1]
    row.find { |share_price, _| share_price.price == price }.last
  end

  def marked_corporations(game)
    game.corporations.select { |corporation| game.par_marker?(corporation) }
  end

  def card_corporations(game)
    game.market_par_rows.flatten(1).flat_map { |_, corporations| corporations }
  end

  it 'lists each major par price in the row below its regional par price' do
    rows = game.market_par_rows.map do |row|
      row.map { |price, _| [price.price, price.type] }
    end

    expect(rows).to eq(
      [[60, 65, 70, 75, 80, 90].map { |price| [price, :par] },
       [75, 80, 90, 100, 110, 120].map { |price| [price, :convert_range] }]
    )
    expect(card_corporations(game)).to be_empty
  end

  it 'shows a floated regional in its regional par card' do
    player = game.players.first
    regional = start_regional!(game, 'LNWR', player, par: 75)
    other = start_regional!(game, 'GWR', player, par: 60)

    expect(corporations_at(game, 75, :par)).to eq([regional])
    expect(corporations_at(game, 100, :convert_range)).to be_empty
    expect(corporations_at(game, 60, :par)).to eq([other])
    expect(marked_corporations(game)).to contain_exactly(regional, other)
  end

  it 'moves a regional to its major par card when it becomes a major' do
    round = stock_round!(game)
    allow(game).to receive(:major_phase?).and_return(true)
    regional = start_regional!(game, 'LNWR', round.current_entity, par: 75)

    convert!(round, regional)

    expect(regional.type).to eq(:major)
    expect(corporations_at(game, 75, :par)).to be_empty
    expect(corporations_at(game, 100, :convert_range)).to eq([regional])
    expect(marked_corporations(game)).to eq([regional])
  end

  it 'keeps a major in its major par card after its share price moves during the stock round' do
    round = stock_round!(game)
    allow(game).to receive(:major_phase?).and_return(true)
    regional = start_regional!(game, 'LNWR', round.current_entity, par: 75)

    convert!(round, regional)
    game.stock_market.move(regional, [2, 5])

    expect(regional.share_price.price).to eq(110)
    expect(corporations_at(game, 100, :convert_range)).to eq([regional])
    expect(corporations_at(game, 110, :convert_range)).to be_empty
  end

  it 'removes a major par card marker at the end of the stock round' do
    round = stock_round!(game)
    allow(game).to receive(:major_phase?).and_return(true)
    regional = start_regional!(game, 'LNWR', round.current_entity, par: 75)

    convert!(round, regional)
    game.stock_market.move(regional, [2, 5])
    game.next_round!

    expect(corporations_at(game, 100, :convert_range)).to be_empty
    expect(card_corporations(game)).to be_empty
    expect(corporations_at(game, 110, :convert_range)).to be_empty
    expect(marked_corporations(game)).to be_empty
  end
end
