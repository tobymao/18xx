# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1862::Game do
  describe '1862_game_end_bank' do
    let(:corporation_id) { 'ECR' }

    context 'when a new corporation must upgrade its home hex to place its marker' do
      it 'offers the merge option before the home upgrade' do
        game = fixture_at_action(589)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.current_entity).to eq(corporation)
        expect(game.round.upgrade_before_token).to include(corporation)
        expect(game.round.active_step).to be_a(Engine::Game::G1862::Step::Merge)
        expect(game.round.actions_for(corporation)).to include('merge', 'pass')
        expect(game.round.actions_for(corporation)).not_to include('lay_tile')
      end

      it 'treats the marker as connected to the track on its home hex' do
        game = fixture_at_action(589)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.round.active_step.mergeable(corporation).map(&:id)).to eq(['E&H'])
      end

      it 'offers the home upgrade after the merge option is declined' do
        game = fixture_at_action(594)
        corporation = game.corporation_by_id(corporation_id)

        expect(game.round.active_step).to be_a(Engine::Game::G1862::Step::HomeUpgrade)
        expect(game.round.actions_for(corporation)).to include('lay_tile')
        expect(game.round.actions_for(corporation)).not_to include('merge')
        expect(corporation.tokens.first.used).to be(false)
      end
    end
  end

  describe '#place_home_token' do
    let(:players) { %w[a b c d e f g h] }
    let(:game) { described_class.new(players) }
    let(:starting_corporation) do
      game.corporations.find { |corporation| game.hex_by_id(corporation.coordinates).tile.exits.empty? }
    end
    let(:other_corporations) { game.corporations - [starting_corporation] }
    let(:earliest_corporation) { other_corporations[0] }
    let(:earlier_corporation) { other_corporations[1] }
    let(:latest_corporation) { other_corporations[2] }
    let(:merging_corporation) { other_corporations[3] }
    let(:home_hex) { game.hex_by_id(starting_corporation.coordinates) }
    let(:home_city) { home_hex.tile.cities.first }

    def place_station_token(corporation)
      token = corporation.next_token
      game.place_token!(home_city, corporation, token, check_tokenable: false)
      token
    end

    before do
      home_hex.lay(Engine::Tile.from_code('two_slot_city', :green, 'city=revenue:30,slots:2'))
    end

    it 'removes the most recently placed token, even when it fills an earlier slot' do
      earliest_token = place_station_token(earliest_corporation)
      earlier_token = place_station_token(earlier_corporation)
      game.destroy_token!(earliest_token)
      latest_token = place_station_token(latest_corporation)

      expect(home_city.tokens).to eq([latest_token, earlier_token])

      game.place_home_token(starting_corporation)

      expect(latest_token.city).to be_nil
      expect(earlier_token.city).to eq(home_city)
      expect(home_city.tokened_by?(starting_corporation)).to be(true)
    end

    it 'treats a token swapped in a merger as placed when the token it replaced was' do
      earlier_token = place_station_token(earlier_corporation)
      latest_token = place_station_token(latest_corporation)
      game.swap_token(merging_corporation, earlier_corporation, earlier_token)
      swapped_token = home_city.tokens.first

      game.place_home_token(starting_corporation)

      expect(latest_token.city).to be_nil
      expect(swapped_token.city).to eq(home_city)
      expect(swapped_token.corporation).to eq(merging_corporation)
    end
  end
end
