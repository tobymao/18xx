# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18India::Game do
  let(:players) { %w[a b] }

  subject(:game) { Engine::Game::G18India::Game.new(players) }

  def make_stop(location_name)
    tile = double('tile', location_name: location_name)
    double('stop', tile: tile)
  end

  describe '#variable_value_city_revenue' do
    let(:kolkata) { double('stop', tile: double('tile', location_name: 'KOLKATA', color: :green), revenue_to_render: 40) }
    let(:haldia) { game.hex_by_id('P19').tile.towns.first }
    let(:dhaka) { game.hex_by_id('R17').tile.cities.first }
    let(:china) { game.hex_by_id('Q10').tile.cities.first }
    let(:nepal) { game.hex_by_id('M10').tile.cities.first }

    def variable_value_city_total(visited_stops, stops: visited_stops, multiplier: nil)
      train = double('train', multiplier: multiplier, distance: 4, name: '4')
      route = double('route', visited_stops: visited_stops, train: train, phase: game.phase)
      variable_stops = stops.select { |stop| stop.tile.color == :red }
      variable_stops.sum { |stop| stop.route_revenue(game.phase, train) } + game.variable_value_city_revenue(route, stops)
    end

    it 'adds the highest-valued Non-Variable City on the route to each printed bonus' do
      expect(variable_value_city_total([kolkata, haldia, dhaka, china])).to eq(50 + 60)
    end

    it 'uses a base of 20 when the route only has Variable Value Cities' do
      expect(variable_value_city_total([china, nepal])).to eq(40 + 30)
    end

    it 'uses a base of 20 when every other stop is worth less' do
      expect(variable_value_city_total([china, haldia])).to eq(40)
    end

    it 'uses the highest-valued Non-Variable City even when the train does not count it' do
      expect(variable_value_city_total([kolkata, dhaka, china], stops: [dhaka, china])).to eq(50 + 60)
    end

    it 'multiplies the whole value for a train that multiplies revenue' do
      expect(variable_value_city_total([kolkata, china], multiplier: 2)).to eq(120)
    end
  end

  describe '#price_movement_chart' do
    let(:guaranty_corporation) { game.corporations.find(&:guaranty_warrant?) }
    let(:corporation) { game.corporations.find { |c| !c.guaranty_warrant? } }

    def dividend_changes(corporation, price, revenues)
      corporation.share_price = game.stock_market.market.first.find { |p| p.price == price }
      step = game.send(:operating_round, 1).steps.find { |s| s.is_a?(Engine::Step::Dividend) }
      revenues.map do |revenue|
        change = step.share_price_change(corporation, revenue)
        next 'none' if change.empty?

        "#{change[:share_times]} #{change[:share_direction] == :right ? '→' : '←'}"
      end
    end

    def charted_changes(*labels)
      game.price_movement_chart.to_h.fetch_values(*labels)
    end

    [[100, [50, 51]], [71, [35, 36]]].each do |price, revenues|
      it "charts dividends around half a share price of #{price} as they move the price" do
        expect(dividend_changes(corporation, price, revenues))
          .to eq(charted_changes('Dividend ≤ 1/2 share price', 'Dividend > 1/2 share price'))
      end
    end

    it 'charts larger dividends as they move the price' do
      expect(dividend_changes(corporation, 100, [100, 199, 200, 299, 300, 399, 400]))
        .to eq(charted_changes('Dividend > 1/2 share price', 'Dividend > 1/2 share price',
                               'Dividend ≥ 2x share price', 'Dividend ≥ 2x share price',
                               'Dividend ≥ 3x share price', 'Dividend ≥ 3x share price',
                               'Dividend ≥ 4x share price'))
    end

    it 'charts paying nothing with and without a Guaranty Warrant' do
      expect(dividend_changes(corporation, 100, [0])).to eq(charted_changes('Dividend 0 or withheld'))
      expect(dividend_changes(guaranty_corporation, 100, [0]))
        .to eq(charted_changes('Dividend 0 or withheld with a Guaranty Warrant'))
    end
  end

  describe '#connection_bonus' do
    # connection_bonus uses the `stops` parameter (paid stops), not visited_stops.
    # A 4E train visits unlimited cities but only pays for 4. This test verifies
    # that the bonus only fires when both pair cities are among the paid stops.

    it 'returns 100 when both Delhi and Kochi are paid stops' do
      stops = [make_stop('DELHI'), make_stop('KOCHI'), make_stop('ALLAHABAD')]
      expect(game.connection_bonus(nil, stops)).to eq(100)
    end

    it 'returns 0 when only one city of the Delhi/Kochi pair is a paid stop' do
      stops = [make_stop('DELHI'), make_stop('ALLAHABAD')]
      expect(game.connection_bonus(nil, stops)).to eq(0)
    end

    it 'returns 80 when both Karachi and Chennai are paid stops' do
      stops = [make_stop('KARACHI'), make_stop('CHENNAI')]
      expect(game.connection_bonus(nil, stops)).to eq(80)
    end

    it 'returns 80 when both Lahore and Kolkata are paid stops' do
      stops = [make_stop('LAHORE'), make_stop('KOLKATA')]
      expect(game.connection_bonus(nil, stops)).to eq(80)
    end

    it 'returns 70 when both Nepal and Mumbai are paid stops' do
      stops = [make_stop('NEPAL'), make_stop('MUMBAI')]
      expect(game.connection_bonus(nil, stops)).to eq(70)
    end

    it 'accumulates multiple bonuses when multiple pairs are all paid stops' do
      stops = [make_stop('DELHI'), make_stop('KOCHI'), make_stop('NEPAL'), make_stop('MUMBAI')]
      expect(game.connection_bonus(nil, stops)).to eq(170)
    end
  end

  describe 'floating the GIPR' do
    subject(:game) { Engine::Game::G18India::Game.new(players, id: 1) }

    let(:gipr) { game.gipr }
    let(:player) { game.players.first }
    let(:other_player) { game.players.last }
    let(:corporation) { game.corporations.find { |candidate| candidate != gipr } }

    before do
      game.phase.next! until game.phase.status.include?('convert_bonds')
      game.bank.spend(1000, corporation)
    end

    def start_round(round)
      game.instance_variable_set(:@round, round)
      round.setup
    end

    def start_stock_round
      start_round(game.send(:new_stock_round))
    end

    def start_corporate_purchases
      corporation.make_manager(player)
      corporation.floated = true
      game.float_corporation(corporation)
      start_round(game.send(:new_operating_round))
      yield if block_given?
      until game.round.active_step.is_a?(Engine::Game::G18India::Step::CorporateBuySharesCompany)
        game.round.process_action(Engine::Action::Pass.new(corporation))
      end
    end

    def give_bond(entity)
      bond = game.bank.companies.find { |company| company.type == :bond }
      game.bank.companies.delete(bond)
      bond.owner = entity
      entity.companies << bond
      bond
    end

    def convert_bond(entity)
      give_bond(entity)
      game.round.process_action(Engine::Action::Choose.new(entity, choice: 'Convert'))
    end

    def convert_unmanaged_bonds(count)
      Array.new(count) { game.convert_bond_to_gipr(corporation, give_bond(corporation)) }
    end

    def sell_from_ipo(entity, count)
      gipr.make_manager(entity)
      gipr.ipo_shares.reject(&:president).first(count).each do |share|
        game.share_pool.transfer_shares(share.to_bundle, entity)
      end
    end

    def expect_floated_with_home_token_pending
      expect(gipr).to be_floated
      expect(gipr.share_price.corporations.count(gipr)).to eq(1)
      expect(game.round.pending_tokens.map { |token| token[:entity] }).to eq([gipr])
      expect(game.round.active_step).to be_a(Engine::Game::G18India::Step::HomeTrack)
    end

    def expect_not_floated
      expect(gipr).not_to be_floated
      expect(gipr.share_price.corporations).not_to include(gipr)
      expect(game.round.pending_tokens).to be_empty
    end

    it 'makes a player the manager when they convert the first share' do
      start_stock_round
      convert_bond(player)

      expect(gipr.owner).to eq(player)
      expect(gipr.percent_to_float).to eq(20)
      expect_not_floated
    end

    it 'floats when a player converts the bond that reaches 30%' do
      sell_from_ipo(other_player, 2)
      start_stock_round
      convert_bond(player)

      expect(gipr.owner).to eq(other_player)
      expect_floated_with_home_token_pending
    end

    it 'floats when a corporation converts the bond that reaches 30%' do
      sell_from_ipo(other_player, 2)
      start_corporate_purchases
      convert_bond(corporation)

      expect_floated_with_home_token_pending

      hex = game.town_to_green_city_hexes.first
      tile = game.round.active_step.upgradeable_tiles(gipr, hex).first
      game.round.process_action(Engine::Action::LayTile.new(gipr, tile: tile, hex: hex, rotation: tile.rotation))

      expect(gipr.tokens.first.hex).to eq(hex)
      expect(game.round.pending_tokens).to be_empty
      expect(game.round.active_step).not_to be_a(Engine::Game::G18India::Step::HomeTrack)
    end

    it 'does not float while corporations own 30% but there is no manager' do
      start_stock_round
      convert_unmanaged_bonds(3)

      expect(gipr.owner).to be_nil
      expect_not_floated
    end

    it 'floats when a player converts a bond after corporations own 30%' do
      start_stock_round
      convert_unmanaged_bonds(3)
      convert_bond(player)

      expect(gipr.owner).to eq(player)
      expect_floated_with_home_token_pending
    end

    it 'floats when a player buys an IPO share after corporations own 30%' do
      start_stock_round
      convert_unmanaged_bonds(3)
      certificate = player.hand.find { |company| company.name == 'GIPR' }
      game.round.process_action(Engine::Action::BuyCompany.new(player, company: certificate, price: certificate.value))

      expect(gipr.owner).to eq(player)
      expect_floated_with_home_token_pending
    end

    it 'floats when a player buys a market share after corporations own 30%' do
      start_stock_round
      convert_unmanaged_bonds(2)
      share = gipr.ipo_shares.find { |ipo_share| ipo_share.buyable && !ipo_share.president }
      game.share_pool.transfer_shares(share.to_bundle, game.share_pool)
      game.round.process_action(Engine::Action::BuyShares.new(player, shares: share, share_price: share.price))

      expect(gipr.owner).to eq(player)
      expect_floated_with_home_token_pending
    end

    it 'does not float again when a bond is converted after floating' do
      sell_from_ipo(player, 3)
      game.float_corporation(gipr)
      start_stock_round
      convert_bond(player)

      expect(gipr.share_price.corporations.count(gipr)).to eq(1)
      expect(game.round.pending_tokens).to be_empty
    end

    it 'lets a player auto-buy the share that floats it after corporations own 30%' do
      start_stock_round
      convert_unmanaged_bonds(3)
      share = gipr.ipo_shares.find { |ipo_share| ipo_share.buyable && !ipo_share.president }
      game.share_pool.transfer_shares(share.to_bundle, game.share_pool)
      program = Engine::Action::ProgramBuyShares.new(
        player, corporation: gipr, until_condition: 'float', from_market: true
      )

      expect(gipr.percent_to_float).to eq(10)

      action = game.round.active_step.activate_program_buy_shares(player, program).first
      expect(action).to be_a(Engine::Action::BuyShares)

      game.round.process_action(action)
      expect_floated_with_home_token_pending
      expect(program.goal_met?(player)).to be(true)
    end

    it 'does not give its home tile the unused French EIC discount of the converting corporation' do
      sell_from_ipo(other_player, 2)
      french_eic = game.company_by_id('P4')
      start_corporate_purchases do
        french_eic.owner = corporation
        corporation.companies << french_eic
        game.round.process_action(Engine::Action::ChooseAbility.new(french_eic, choice: 'use'))
      end
      convert_bond(corporation)
      hex = game.town_to_green_city_hexes.find { |town| town.tile.upgrades.sum(&:cost).positive? }
      terrain_cost = hex.tile.upgrades.sum(&:cost)
      tile = game.round.active_step.upgradeable_tiles(gipr, hex).first

      expect(french_eic).to be_closed
      expect do
        game.round.process_action(Engine::Action::LayTile.new(gipr, tile: tile, hex: hex, rotation: tile.rotation))
      end.to change(gipr, :cash).by(-terrain_cost)
    end

    describe 'after it has closed' do
      def close_gipr
        start_corporate_purchases do
          sell_from_ipo(other_player, 3)
          game.float_corporation(gipr)
          game.close_corporation(gipr)
        end
      end

      it 'does not offer corporations a bond conversion' do
        close_gipr
        give_bond(corporation)

        expect(gipr).to be_closed
        expect(game.round.active_step.choice_available?(corporation)).to be(false)
      end

      it 'does not offer players a bond conversion' do
        close_gipr
        start_stock_round
        give_bond(player)

        expect(game.round.active_step.choice_available?(player)).to be(false)
      end
    end
  end
end
