# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18India::Game do
  def corporations_by_city(tile)
    tile.cities.map { |city| city.tokens.map { |token| token&.corporation } }
  end

  describe 'TR-Nepal-Home-Token' do
    let(:game) { fixture_at_action(123, clear_cache: true) }
    let(:nepal) { game.hex_by_id('M10').tile }
    let(:p5) { game.company_by_id('P5') }
    let(:eir) { game.corporation_by_id('EIR') }
    let(:ncr) { game.corporation_by_id('NCR') }
    let(:nwr) { game.corporation_by_id('NWR') }
    let(:tr) { game.corporation_by_id('TR') }

    def place_p5_station(city)
      game.process_action(Engine::Action::PlaceToken.new(p5, city: city, slot: 0, tokener: eir)).maybe_raise!
    end

    it 'keeps the last city in Nepal open for the home token of TR' do
      last_city = nepal.cities.first
      place_p5_station(last_city)

      expect(last_city.tokenable?(nwr, free: true)).to be(false)
      expect(last_city.blocks?(nwr)).to be(false)

      game.place_home_token(tr)

      expect(corporations_by_city(nepal)).to eq([[tr, eir], [ncr]])
      expect(game.round.pending_tokens).to be_empty
    end

    it 'keeps the second city for TR when the first one is taken' do
      nepal.cities.last.tokens.first.remove!
      nepal.cities.first.place_token(ncr, ncr.find_token_by_type, free: true)

      place_p5_station(nepal.cities.last)
      game.place_home_token(tr)

      expect(corporations_by_city(nepal)).to eq([[ncr], [tr, eir]])
    end

    it 'leaves TR to choose its city when the station goes in a full one' do
      place_p5_station(nepal.cities.last)
      game.place_home_token(tr)

      expect(corporations_by_city(nepal)).to eq([[nil], [ncr, eir]])
      expect(game.round.pending_tokens.map { |pending| pending[:entity] }).to eq([tr])
      expect(nepal.cities.first.tokenable?(tr, free: true)).to be(true)
    end

    it 'does not offer P5 during the track step' do
      game = fixture_at_action(122, clear_cache: true)

      expect(game.round.active_step).to be_a(Engine::Game::G18India::Step::Track)
      expect(game.round.actions_for(game.company_by_id('P5'))).to be_empty
    end
  end

  describe '#hold_last_slot_for_home_token!' do
    let(:game) { described_class.new(%w[a b c], seed: 1) }
    let(:mumbai) { game.hex_by_id('D23').tile }
    let(:br) { game.corporation_by_id('BR') }
    let(:others) { game.corporations.reject { |corporation| [br, game.gipr].include?(corporation) } }

    def place_station(corporation, city, **)
      city.place_token(corporation, corporation.find_token_by_type, free: true, **)
    end

    it 'keeps the last slot in Mumbai open for the home token of BR' do
      double_city, single_city = mumbai.cities
      place_station(others[0], double_city)
      place_station(others[1], single_city)

      game.hold_last_slot_for_home_token!(double_city, others[2])
      place_station(others[2], double_city, cheater: 1)
      game.place_home_token(br)

      expect(corporations_by_city(mumbai)).to eq([[others[0], br, others[2]], [others[1]]])
    end

    it 'does nothing while another city in Mumbai is open' do
      place_station(others[0], mumbai.cities.last)

      expect { game.hold_last_slot_for_home_token!(mumbai.cities.first, others[1]) }.not_to(change { mumbai.reservations.dup })
    end
  end
end
