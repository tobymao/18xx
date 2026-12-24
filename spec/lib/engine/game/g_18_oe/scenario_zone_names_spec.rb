# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE scenario track rights zone names and E/F discount text (PB 6.1.3, 6.2.4)' do
  include G18OESpecHelpers

  def legend_rows(game)
    game.map_legend('#000000').drop(2).map { |row| row.map { |cell| cell[:text] } }
  end

  def expect_zone_discount(game, phrase)
    %w[E F].select { |id| game.corporation_by_id(id) }.each do |id|
      expect(game.corporation_by_id(id).abilities.first.description)
        .to include("construction within #{phrase} when the RR has track rights there")
    end
  end

  it 'names the extra scenario zone in the legend and E/F discounts, leaving other titles unchanged' do
    sp_it = new_game(%w[a b], klass: Engine::Game::G18OESPIT::Game)
    ru_ah_it = new_game(%w[a b], klass: Engine::Game::G18OERUAHIT::Game)
    other = new_game(%w[a b], klass: Engine::Game::G18OERUAH::Game)

    expect(legend_rows(sp_it)).to include(['Balkan (BAL)', '£10', '2'])
    expect(legend_rows(ru_ah_it)).to include(['Bulgaria, Romania, Serbia (BRS)', '£10', '0'])
    expect_zone_discount(sp_it, 'Spain/Portugal, Italy, Sweden/Norway/Denmark, Russia or Balkan')
    expect_zone_discount(ru_ah_it, 'Spain/Portugal, Italy, Sweden/Norway/Denmark, Russia or Bulgaria/Romania/Serbia')
    expect_zone_discount(other, 'Spain/Portugal, Italy, Sweden/Norway/Denmark or Russia')
  end
end
