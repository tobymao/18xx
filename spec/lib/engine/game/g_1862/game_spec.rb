# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1862::Game do
    let(:players) { %w[a b c d e f g h] }
    let(:game) { described_class.new(players) }

    describe '#place_home_token' do
      let(:starting_corporation) do
        game.corporations.find { |corporation| game.hex_by_id(corporation.coordinates).tile.exits.empty? }
      end
      let(:other_corporations) { game.corporations - [starting_corporation] }
      let(:earliest_corporation) { other_corporations[0] }
      let(:earlier_corporation) { other_corporations[1] }
      let(:latest_corporation) { other_corporations[2] }
      let(:home_hex) { game.hex_by_id(starting_corporation.coordinates) }
      let(:home_city) { home_hex.tile.cities.first }

      def place_station_token(corporation)
        token = corporation.next_token
        home_city.place_token(corporation, token, check_tokenable: false)
        game.record_token_placement!(token)
        token
      end

      before do
        home_hex.lay(Tile.from_code('two_slot_city', :green, 'city=revenue:30,slots:2'))
      end

      it 'removes the most recently placed token, even when it fills an earlier slot' do
        earliest_token = place_station_token(earliest_corporation)
        earlier_token = place_station_token(earlier_corporation)
        earliest_token.remove!
        latest_token = place_station_token(latest_corporation)

        expect(home_city.tokens).to eq([latest_token, earlier_token])

        game.place_home_token(starting_corporation)

        expect(latest_token.city).to be_nil
        expect(earlier_token.city).to eq(home_city)
        expect(home_city.tokened_by?(starting_corporation)).to be(true)
      end
    end
  end
end
