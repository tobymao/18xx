# frozen_string_literal: true

require './spec/spec_helper'
require './spec/lib/engine/game/g_18_oe/helpers'
require 'view/game/hex'
require 'view/game/part/city_slot'

describe View::Game::Part::CitySlot do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }
  let(:operating) { start_major!(game, 'LNWR', player) }
  let(:hex) { game.hex_by_id('J27') }
  let(:city) { hex.tile.cities.first }

  before do
    give_company!(player, game.company_by_id('WS'))
    give_company!(player, game.company_by_id('SHTC'))
    game.minor_merged
    round = Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::Token], round_num: 1)
    round.entities = [operating]
    round.instance_variable_set(:@current_operator, operating)
    game.instance_variable_set(:@round, round)
  end

  it 'handles multiple token abilities of the presidential player when clicking an occupied slot' do
    token = city.tokens.compact.first
    slot = described_class.new(nil, game: game, tile: city.tile, city: city, token: token,
                                    slot_index: city.tokens.index(token), edge: nil, radius: 20, region_use: {})
    allow(slot).to receive(:store)
    allow(slot).to receive(:process_action)

    expect { slot.on_click(double(JS: double(stopPropagation: nil))) }.not_to raise_error
  end
end
