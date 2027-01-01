# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1868WY::Game do
  describe '#event_close_pure_oil!' do
    let(:game) { described_class.new(%w[a b c]) }
    let(:hex) { game.hex_by_id('K5') }

    before { hex.location_name = described_class::GHOST_TOWN_NAME }

    it 'leaves the hex alone if it already busted to a Ghost Town' do
      hex.lay(game.tile_by_id('544g-0'))
      game.instance_variable_set(:@pure_oil_hex, hex)

      game.event_close_pure_oil!

      expect(hex.tile.name).to eq('544g')
      expect(game.pure_oil).to be_closed
    end

    it 'busts a camp that was placed on a Ghost Town' do
      game.pure_oil.owner = game.dpr
      hex.lay(game.tile_by_id('7-0'))
      game.place_pure_oil(hex)
      expect(hex.tile.name).to eq('5b')

      game.event_close_pure_oil!

      expect(hex.tile.name).to eq('7')
    end
  end

  describe 144_719 do
    it 'attaching the "Big Boy" locomotive token' do
      # OR 3.1
      # RCL attaches the token to a 3+2, making a [4+3]
      game = fixture_at_action(283)

      expect(game.big_boy_train.id).to eq('3-3')
      expect(game.big_boy_train.name).to eq('[4+3]')
      expect(game.big_boy_train_original.id).to eq('3-3')
      expect(game.big_boy_train_original.name).to eq('3+2')
      expect(game.big_boy_train_dh_original).to eq(nil)

      # RCL combines the 2+2 and [4+3] to a [6+5]
      game.process_to_action(363)
      expect(game.big_boy_train.id).to eq('2-4_3-3-0')
      expect(game.big_boy_train.name).to eq('[6+5]')
      expect(game.big_boy_train_original.id).to eq('2-4_3-3-0')
      expect(game.big_boy_train_original.name).to eq('5+4')
      expect(game.big_boy_train_dh_original.id).to eq('3-3')
      expect(game.big_boy_train_dh_original.name).to eq('3+2')

      # RCL is done running the [6+5]
      game.process_to_action(365)
      expect(game.big_boy_train.id).to eq('3-3')
      expect(game.big_boy_train.name).to eq('[4+3]')
      expect(game.big_boy_train_original.id).to eq('3-3')
      expect(game.big_boy_train_original.name).to eq('3+2')
      expect(game.big_boy_train_dh_original).to eq(nil)

      # RCL bought a 4+3 and moved the token to it
      # end of RCL in OR 3.1
      game.process_to_action(367)
      expect(game.big_boy_train.id).to eq('4-0')
      expect(game.big_boy_train.name).to eq('[5+4]')
      expect(game.big_boy_train_original.id).to eq('4-0')
      expect(game.big_boy_train_original.name).to eq('4+3')
      expect(game.big_boy_train_dh_original).to eq(nil)

      # after another company finishes running double-headed trains, RCL and
      # the Big Boy should be unaffected
      game.process_to_action(385)
      expect(game.big_boy_train.id).to eq('4-0')
      expect(game.big_boy_train.name).to eq('[5+4]')
      expect(game.big_boy_train_original.id).to eq('4-0')
      expect(game.big_boy_train_original.name).to eq('4+3')
      expect(game.big_boy_train_dh_original).to eq(nil)

      # OR 3.2
      # should be the same as end of OR 3.1
      game.process_to_action(433)
      expect(game.big_boy_train.id).to eq('4-0')
      expect(game.big_boy_train.name).to eq('[5+4]')
      expect(game.big_boy_train_original.id).to eq('4-0')
      expect(game.big_boy_train_original.name).to eq('4+3')
      expect(game.big_boy_train_dh_original).to eq(nil)
    end
  end

  describe 'P8 The Pure Oil Camp' do
    it 'can only be placed on hexes without a revenue location' do
      game = Engine::Game::G1868WY::Game.new(%w[Alice Bob Carl Dana], id: 'test')
      p8 = game.company_by_id('P8')
      assign_hexes = p8.all_abilities.find { |ability| ability.type == :assign_hexes }
      hexes = assign_hexes.hexes.map { |hex_id| game.hex_by_id(hex_id) }

      expect(hexes.reject { |hex| hex.tile.cities.empty? && hex.tile.towns.empty? }).to be_empty
      expect(assign_hexes.hexes).to include('K19')
      expect(assign_hexes.hexes).not_to include('B12', 'L20')
    end
  end

  describe 144_719 do
    describe 'Ames Brothers private' do
      it 'does not let the owner buy the reserved UP share for cash' do
        game = fixture_at_action(39, clear_cache: true)
        player = game.company_by_id('P11').owner
        player.set_cash(200, game.bank)

        game.process_action(Engine::Action::BuyShares.new(player, shares: game.up_double_share))

        expect(game.exception.message).to eq('Cannot buy a share of UP')
      end

      it 'exchanges the private for the double share and lets the owner sell it' do
        game = fixture_at_action(39, clear_cache: true)
        company = game.company_by_id('P11')
        player = company.owner
        cash = game.union_pacific.cash

        game.process_action(Engine::Action::BuyShares.new(company, shares: game.up_double_share))
        game.maybe_raise!

        expect(company).to be_closed
        expect(game.union_pacific.cash).to eq(cash + (2 * game.union_pacific.share_price.price))
        expect(player.shares_of(game.union_pacific)).to contain_exactly(game.up_double_share)
        expect(game.active_step.actions(player)).to include('sell_shares')
      end

      it 'does not exchange the private for any other share' do
        game = fixture_at_action(39, clear_cache: true)
        company = game.company_by_id('P11')
        share = game.union_pacific.ipo_shares.find(&:buyable)

        game.process_action(Engine::Action::BuyShares.new(company, shares: share))

        expect(game.exception.message).to eq('Cannot exchange P11 for UP')
      end

      it 'disables auto buy when the owner cannot buy the reserved UP share' do
        game = fixture_at_action(39, clear_cache: true)
        player = game.company_by_id('P11').owner
        program = Engine::Action::ProgramBuyShares.new(
          player,
          corporation: game.union_pacific,
          until_condition: 1,
          sources: [:ipo]
        )

        action = game.round.active_step.activate_program_buy_shares(player, program).first

        expect(action).to be_a(Engine::Action::ProgramDisable)
        expect(action.reason).to eq('Cannot buy UP from Treasury')
      end
    end

    describe 'Ames Brothers double share' do
      def dump_up_presidency(game)
        3.times { game.process_action(Engine::Action::Pass.new(game.current_entity)) }
        president = game.current_entity
        shares = %w[UP_0 UP_1 UP_3].map { |id| game.share_by_id(id) }
        game.process_action(Engine::Action::SellShares.new(president, shares: shares, percent: 40))
        game.maybe_raise!
      end

      it 'lets the double share holder buy shares and keep the Ames Brothers cert' do
        game = fixture_at_action(490, clear_cache: true)
        player = game.player_by_id(690)
        dump_up_presidency(game)

        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::DoubleShareProtection)
        expect(game.active_step.active_entities).to eq([player])

        game.process_action(Engine::Action::Choose.new(player, choice: 1))
        game.maybe_raise!

        expect(game.union_pacific.owner).to eq(player)
        expect(player.shares_of(game.union_pacific).map(&:id)).to contain_exactly('UP_7', 'UP_0')
        expect(game.share_pool.shares_of(game.union_pacific).map(&:id))
          .to contain_exactly('UP_6', 'UP_1', 'UP_3', 'UP_5')
      end

      it 'lets the double share holder swap the Ames Brothers cert for the presidency' do
        game = fixture_at_action(490, clear_cache: true)
        player = game.player_by_id(690)
        dump_up_presidency(game)

        game.process_action(Engine::Action::Choose.new(player, choice: 0))
        game.maybe_raise!

        expect(game.union_pacific.owner).to eq(player)
        expect(player.shares_of(game.union_pacific).map(&:id)).to contain_exactly('UP_5', 'UP_0')
        expect(game.share_pool.shares_of(game.union_pacific).map(&:id))
          .to contain_exactly('UP_6', 'UP_1', 'UP_3', 'UP_7')
      end
    end
  end

  describe 'tokenless DPR' do
    describe 'tokenless_dpr_choose_new_home' do
      it 'must choose home city when started' do
        game = fixture_at_action(540)

        expect(game.dpr.floated?).to eq(false)
        expect(game.dpr.coordinates).to eq(nil)
        expect(game.tokenless_dpr?(game.dpr)).to eq(true)
        expect(game.dpr.next_token.price).to eq(0)
        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::HomeToken)
        expect(game.current_entity).to eq(game.dpr)
      end

      it 'if not floated when started (phase 5+), reserves home city' do
        game = fixture_at_action(540)

        expect(game.phase.name).to eq('6')
        expect(game.hex_by_id('K15').tile.reserved_by?(game.dpr)).to eq(false)

        game.process_to_action(541)

        expect(game.dpr.coordinates).to eq('K15')
        expect(game.hex_by_id('K15').tile.cities[0].reserved_by?(game.dpr)).to eq(true)
        expect(game.dpr.floated?).to eq(false)
        expect(game.tokenless_dpr?(game.dpr)).to eq(true)
        expect(game.dpr.next_token.price).to eq(0)
      end

      it 'home token is placed when floated' do
        game = fixture_at_action(553)

        expect(game.dpr.coordinates).to eq('K15')
        expect(game.hex_by_id('K15').tile.reserved_by?(game.dpr)).to eq(false)
        expect(game.dpr.floated?).to eq(true)
        expect(game.tokenless_dpr?(game.dpr)).to eq(false)
        expect(game.dpr.tokens.first.hex.id).to eq('K15')
      end

      it "BUSTS removes DPR's only token" do
        game = fixture_at_action(689)

        expect(game.tokenless_dpr?(game.dpr)).to eq(false)
        expect(game.dpr.coordinates).to eq('K15')
        expect(game.dpr.tokens.first.hex.id).to eq('K15')
        expect(game.dpr.next_token.price).to eq(40)

        game.process_to_action(690)

        expect(game.tokenless_dpr?(game.dpr)).to eq(true)
        expect(game.dpr.coordinates).to eq(nil)
        expect(game.dpr.tokens.first.hex).to eq(nil)
        expect(game.dpr.next_token.price).to eq(0)
      end

      it 'may choose any city as home on next OR but cannot lay track' do
        game = fixture_at_action(722)

        expect(game.tokenless_dpr?(game.dpr)).to eq(true)
        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::Dividend)
        expect(game.current_entity).to eq(game.corporation_by_id('FE&MV'))

        game.process_to_action(723)

        expect(game.tokenless_dpr?(game.dpr)).to eq(true)
        expect(game.current_entity).to eq(game.dpr)
        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::Token)
        expect(game.dpr.coordinates).to eq(nil)

        # can only place token in cities with available slots and a tile laid
        # there (so Boomtowns that have developed into Boom Cities but have no
        # tile are not available)
        expect(game).to have_available_hexes(%w[C9 C11 D20 D24 H18 J6 L2 M21 M25])

        game.process_to_action(724)

        expect(game.tokenless_dpr?(game.dpr)).to eq(false)
        expect(game.dpr.coordinates).to eq('H18')
        expect(game.dpr.tokens.first.hex.id).to eq('H18')
      end
    end

    describe 'tokenless_dpr_cannot_token_during_sr_can_lay_track_for_home' do
      it 'places token immediately when home is chosen if floated' do
        game = fixture_at_action(403)

        expect(game.dpr.floated?).to eq(true)
        expect(game.dpr.coordinates).to eq(nil)

        game.process_to_action(404)

        expect(game.dpr.floated?).to eq(true)
        expect(game.dpr.coordinates).to eq('C11')
      end

      it 'does not allow DPR to place home token during SR' do
        game = fixture_at_action(589)

        expect(game.current_entity).to eq(game.dpr.owner)
        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::StockRoundAction)
        expect(game.active_step.actions(game.dpr.owner)).not_to include('place_token')
      end

      it 'skips the track step if there are any available token slots on the map' do
        game = fixture_at_action(676)

        expect(game.current_entity).to eq(game.corporation_by_id('WNW'))
        expect(game.home_token_locations(game.dpr)).not_to eq([])

        game.process_to_action(677)

        expect(game.current_entity).to eq(game.dpr)
        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::Token)
      end

      it 'can upgrade lay/upgrade a tile if no cities are availbe for its new home, then must place token' do
        game = fixture_at_action(743)

        expect(game.active_step.class).to eq(Engine::Game::G1868WY::Step::Track)
        expect(game.current_entity).to eq(game.dpr)

        # cities should be available, regardless of whether an upgrade that
        # opens a new slot exists
        expect(game).to have_available_hexes(%w[B16 C9 H10 H18 I9 J6 K15 K17 L2 L8 L10 M21 M25])

        game.process_to_action(744)

        # must place the token in the laid hex
        token_step = game.active_step
        expect(token_step.class).to eq(Engine::Game::G1868WY::Step::Token)
        expect(game.tokenless_dpr?(game.dpr)).to eq(true)
        expect(token_step.actions(game.dpr)).to eq(['place_token'])
        expect(game).to have_available_hexes(%w[L10])
      end
    end
  end
end
