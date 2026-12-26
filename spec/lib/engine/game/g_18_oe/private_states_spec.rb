# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE private face-up, face-down, and removed states (§6.1, §14)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:player) { game.players.first }

  def operating_round_for(entity)
    round = enter_round!(game, game.operating_round(1))
    round.entities = [entity]
    round.instance_variable_set(:@current_operator, entity)
    round
  end

  describe 'face-up' do
    it 'pays revenue at the start of the OR and counts as a certificate' do
      company = give_company!(player, game.company_by_id('RSC'))

      expect(game.num_certs(player)).to eq(1)
      expect { game.payout_companies }.to change { player.cash }.by(company.revenue)
    end
  end

  describe 'face-down' do
    it 'removes the two £20 privates immediately when closed' do
      %w[RSC PeC].each do |sym|
        company = give_company!(player, game.company_by_id(sym))
        game.flip_private!(company)

        expect(company).to be_closed
        expect(company.owner).to be_nil
        expect(player.companies).not_to include(company)
        expect(game.face_down_private?(company)).to be(false)
      end
    end

    it 'keeps other privates owned with their power usable even with no board item' do
      %w[WS HMLC BBE SML].each do |sym|
        company = give_company!(player, game.company_by_id(sym))
        ability_count = company.all_abilities.size
        game.flip_private!(company)

        expect(company.closed?).to be(false)
        expect(company.owner).to eq(player)
        expect(player.companies).to include(company)
        expect(game.face_down_private?(company)).to be(true)
        expect(company.all_abilities.size).to eq(ability_count)
      end
    end

    it 'stays owned with its ability while its board item remains, then is removed when it is gone' do
      wcf = give_company!(player, game.company_by_id('WCF'))
      placeholder = game.wcf_placeholder

      game.flip_private!(wcf)

      expect(wcf.owner).to eq(player)
      expect(wcf.closed?).to be(false)
      expect(game.face_down_private?(wcf)).to be(true)
      expect(game.company_status_str(wcf)).to eq('Face down')
      expect(wcf.revenue).to eq(0)
      expect(game.num_certs(player)).to eq(0)
      expect(game.wcf_placeholder).to eq(placeholder)
      expect(lille = game.lille_city).not_to be_nil
      expect(lille.extra_tokens).to include(placeholder)

      game.remove_wcf_placeholder!

      expect(wcf).to be_closed
      expect(wcf.owner).to be_nil
    end
  end

  describe 'pass-through token privates' do
    let(:shtc) { give_company!(player, game.company_by_id('SHTC')) }
    let(:operator) { start_major!(game, 'LNWR', player) }
    let(:city) { game.hexes.find { |hex| game.pass_through_hex?(shtc, hex) }.tile.cities.first }

    def place_token!(round)
      act!(round, Engine::Action::PlaceToken.new(shtc, city: city, tokener: operator))
    end

    before do
      game.minor_regional_order.delete(operator)
      game.minor_regional_order.unshift(operator)
      @round = enter_round!(game, game.operating_round(1))
      @round.setup
      round_step(@round, Engine::Step::Track).pass!
    end

    it 'stays face up after placing the token, keeps the token valid, and keeps paying and counting a certificate' do
      shtc
      certs = game.num_certs(player)

      place_token!(@round)

      expect(game.face_down_private?(shtc)).to be(false)
      expect(shtc.owner).to eq(player)
      expect(shtc.revenue).to eq(15)
      expect(game.company_status_str(shtc)).to be_nil
      expect(game.num_certs(player)).to eq(certs)
      expect(game.abilities(shtc, :token)).to be_nil
      expect { game.payout_companies }.to change { player.cash }.by(15)
      expect(game.pass_through_cities(operator)).to include(city)
    end

    it 'keeps the token valid while face down and is removed when the token leaves play' do
      place_token!(@round)
      token = operator.tokens.find { |t| t.type == :pass_through }
      certs = game.num_certs(player)

      game.flip_private!(shtc)

      expect(game.face_down_private?(shtc)).to be(true)
      expect(shtc.owner).to eq(player)
      expect(shtc.revenue).to eq(0)
      expect(game.company_status_str(shtc)).to eq('Face down')
      expect(game.num_certs(player)).to eq(certs - 1)
      expect { game.payout_companies }.not_to change(player, :cash)
      expect(game.pass_through_cities(operator)).to include(city)

      game.remove_token_from_play!(token)

      expect(shtc).to be_closed
      expect(shtc.owner).to be_nil
    end

    it 'stays face up and keeps collecting income when its token leaves play' do
      place_token!(@round)
      token = operator.tokens.find { |t| t.type == :pass_through }

      game.remove_token_from_play!(token)

      expect(shtc.closed?).to be(false)
      expect(shtc.owner).to eq(player)
      expect(shtc.revenue).to eq(15)
      expect { game.payout_companies }.to change { player.cash }.by(15)
    end

    it 'removes the token from the board and corporation when the private is removed' do
      place_token!(@round)
      token = operator.tokens.find { |t| t.type == :pass_through }

      game.remove_private!(shtc)

      expect(shtc).to be_closed
      expect(shtc.owner).to be_nil
      expect(shtc.abilities).to be_empty
      expect(city.extra_tokens).not_to include(token)
      expect(operator.tokens).not_to include(token)
      expect(game.pass_through_cities(operator)).to be_empty
      expect { game.payout_companies }.not_to change(player, :cash)
    end
  end

  describe 'HMLC token removal' do
    let(:hmlc) { give_company!(player, game.company_by_id('HMLC')) }
    let(:rr) { start_major!(game, 'LNWR', player) }
    let(:blank) { game.hex_by_id('S38') }
    let(:town_hex) { game.hex_by_id('R51') }

    def place!(hex)
      round = operating_round_for(rr)
      assign_step = round_step(round, Engine::Game::G18OE::Step::Assign)
      assign_step.process_assign(Engine::Action::Assign.new(hmlc, target: hex))
    end

    def supply(name)
      game.tiles.find { |tile| tile.name == name }
    end

    def lay!(hex, name, rotation = 0)
      tile = supply(name)
      tile.rotate!(rotation)
      game.update_tile_lists(tile, hex.tile)
      hex.lay(tile)
      tile
    end

    it 'restores a printed town and removes the token when the private is removed' do
      original_revenue = town_hex.tile.towns.first.revenue[:yellow]
      place!(town_hex)
      expect(town_hex.tile.towns.first.revenue[:yellow]).to eq(0)

      game.remove_private!(hmlc)

      expect(town_hex.assigned?('HMLC')).to be(false)
      expect(town_hex.tile.towns.first.revenue[:yellow]).to eq(original_revenue)
      expect(hmlc).to be_closed
    end

    it 'removes an added town from a blank hex when the private is removed' do
      place!(blank)
      expect(blank.tile.towns).not_to be_empty

      game.remove_private!(hmlc)

      expect(blank.assigned?('HMLC')).to be(false)
      expect(blank.tile.towns).to be_empty
    end

    it 'restores the original track tile when the private is removed' do
      lay!(blank, '9', 1)
      place!(blank)
      expect(blank.tile.name).to eq('4')

      game.remove_private!(hmlc)

      expect(blank.tile.name).to eq('9')
      expect(blank.assigned?('HMLC')).to be(false)
    end
  end

  describe 'BBE token removal' do
    let(:bbe) { give_company!(player, game.company_by_id('BBE')) }
    let(:rr) { start_major!(game, 'LNWR', player) }
    let(:hex) { game.hex_by_id('J23') }

    before do
      game.minor_merged
      allow(game).to receive(:cross_water_tile_fee).and_return(0)
      bbe
      @round = enter_round!(game, game.operating_round(1))
      @round.entities = [rr]
      @round.instance_variable_set(:@current_operator, rr)
      step = round_step(@round, Engine::Game::G18OE::Step::SpecialTrack)
      tile = step.upgradeable_tiles(bbe, hex).first
      step.process_lay_tile(Engine::Action::LayTile.new(bbe, tile: tile, hex: hex, rotation: tile.legal_rotations.first))
    end

    it 'keeps tokens valid and the ability usable when face down, and clears the board when removed' do
      expect(game.face_down_private?(bbe)).to be(false)
      expect(game.abilities(bbe, :tile_lay, time: 'owning_player_track')).not_to be_nil

      game.flip_private!(bbe)

      expect(game.face_down_private?(bbe)).to be(true)
      expect(game.abilities(bbe, :tile_lay, time: 'owning_player_track')).not_to be_nil
      expect(game.brandt_token_placeable?(rr)).to be(true)
      expect(hex.assigned?('BBE')).to be(true)
      expect(hex.tile.upgrades.map(&:cost)).to eq([45])

      game.remove_private!(bbe)

      expect(bbe).to be_closed
      expect(hex.assigned?('BBE')).to be(false)
      expect(hex.tile.upgrades).to be_empty
    end
  end

  describe 'removed' do
    it 'pays no income, has no abilities, is closed, and frees the certificate' do
      company = give_company!(player, game.company_by_id('RSC'))
      expect(game.num_certs(player)).to eq(1)

      game.remove_private!(company)

      expect(company).to be_closed
      expect(company.owner).to be_nil
      expect(company.abilities).to be_empty
      expect(game.num_certs(player)).to eq(0)
      expect { game.payout_companies }.not_to change(player, :cash)
    end
  end
end
