# frozen_string_literal: true

require 'spec_helper'
require 'engine/auto_router'

describe Engine::Game::G1892CT::Game do
  let(:game) { described_class.new(%w[a b c], seed: 1) }

  def available_syms
    game.buyable_bank_owned_companies.map(&:sym)
  end

  def advance_to_phase(name)
    game.phase.next! until game.phase.name == name
  end

  def pass_all
    game.players.size.times { game.process_action(Engine::Action::Pass.new(game.current_entity)) }
  end

  def round_name
    game.round.class.name.split('::').last
  end

  describe 'investor privates' do
    it 'creates one investor private per corporation' do
      investors = game.companies.select { |company| game.investor?(company) }

      expect(investors.size).to eq(game.corporations.size)
      expect(investors.map { |company| game.investor_corporation(company) }).to match_array(game.corporations)
      expect(game.company_by_id('INV-ENR').name).to eq('Investor: Egyptian National Railways')
    end

    it 'starts without an owner and is not available' do
      investors = game.companies.select { |company| game.investor?(company) }

      expect(investors.map(&:owner).uniq).to eq([nil])
      expect(available_syms).not_to include(*investors.map(&:sym))
    end
  end

  describe 'regular privates' do
    it 'start in the bank pool' do
      regular = game.companies.reject { |company| game.investor?(company) }

      expect(regular.map(&:owner).uniq).to eq([game.bank])
    end

    it 'offers only yellow privates in the first stock round' do
      pass_all

      expect(game.round).to be_a(Engine::Round::Stock)
      expect(game.round.active_step.buyable_bank_owned_companies(game.current_entity).map(&:sym))
        .to match_array(%w[ATCo CTCo PhSN 2PT])
    end

    it 'makes privates available by phase colour' do
      expect(available_syms).to match_array(%w[ATCo CTCo PhSN 2PT])

      advance_to_phase('B')
      expect(available_syms).to match_array(%w[ATCo CTCo PhSN 2PT BTLC SCMC DT&E CdCS SD&O MB&S DALi 3TR])

      advance_to_phase('D')
      expect(available_syms).to include('DLEg', 'SSSC')
      expect(available_syms).not_to include('ANCo')

      advance_to_phase('G')
      expect(available_syms).to include('ANCo')
    end
  end

  describe 'round sequence' do
    it 'starts with a loan round in which players can only pass, in player order' do
      expect(game.round).to be_a(Engine::Game::G1892CT::Round::Loan)

      game.players.each do |player|
        expect(game.current_entity).to eq(player)
        expect(game.round.active_step.actions(player)).to eq(%w[pass])
        game.process_action(Engine::Action::Pass.new(player))
      end

      expect(game.round).to be_a(Engine::Round::Stock)
    end

    it 'starts phase F with a wartime 2+2 that rusts the earlier 2+2 and rusts on the 3D+3' do
      trains = described_class::TRAINS.to_h { |train| [train[:name], train] }

      expect(described_class::PHASES.find { |phase| phase[:name] == 'F' }[:on]).to eq('2+2W')
      expect(trains['2+2W'][:distance]).to eq(trains['2+2'][:distance])
      expect(trains['2+2W'].values_at(:price, :num, :rusts_on)).to eq([450, 2, '3D+3'])
      expect(trains['2+2'][:rusts_on]).to eq('2+2W')
      expect(trains).not_to include('4T')
    end

    it 'runs an auction round after the stock round and before the operating rounds' do
      pass_all
      company = game.company_by_id('ATCo')
      game.process_action(Engine::Action::BuyCompany.new(game.players.first, company: company, price: company.value))
      pass_all

      messages = game.log.map(&:message)
      auction_round = messages.index('-- Auction Round 1 --')
      expect(messages[auction_round - 1]).to eq('b has priority deal')
      expect(messages[auction_round + 1]).to eq('Auction Round passes')
      expect(messages[auction_round + 2]).to eq('-- Operating Round 1.1 (of 2) --')
    end

    it 'runs two operating rounds in every phase' do
      expect(described_class::PHASES.map { |phase| phase[:operating_rounds] }.uniq).to eq([2])
    end

    it 'runs a bank round after the operating rounds, then a loan round starting with the priority deal' do
      pass_all
      company = game.company_by_id('ATCo')
      game.process_action(Engine::Action::BuyCompany.new(game.players.first, company: company, price: company.value))
      pass_all

      messages = game.log.map(&:message)
      bank_round = messages.index('-- Bank Round 1 --')
      expect(messages.index('-- Operating Round 1.2 (of 2) --')).to be < bank_round
      expect(messages[bank_round + 1]).to eq('Bank Round passes')
      expect(messages[bank_round + 2]).to eq('-- Loan Round 2 --')
      expect(game.players.first.history.map(&:round_name)).to include('BR')
      expect(round_name).to eq('Loan')
      expect(game.turn).to eq(2)
      expect(game.current_entity.name).to eq('b')
    end
  end

  describe 'train and port privates' do
    let(:player) { game.players.first }
    let(:corporation) { game.corporation_by_id('ENR') }

    def transfer(company, entity)
      company.owner.companies.delete(company) if company.owner.respond_to?(:companies)
      company.owner = entity
      entity.companies << company
    end

    def buy_in_stock_round(sym)
      company = game.company_by_id(sym)
      game.process_action(Engine::Action::BuyCompany.new(game.current_entity, company: company, price: company.value))
      company
    end

    def sell_to_corporation(company)
      seller = company.owner
      transfer(company, corporation)
      game.after_sell_company(corporation, company, company.value, seller)
    end

    def upcoming_count(name)
      game.depot.upcoming.count { |train| train.name == name }
    end

    it 'gives 2PT a face value of 20 and 3TR a face value of 50, with no revenue' do
      expect(%w[2PT 3TR].map { |sym| [game.company_by_id(sym).value, game.company_by_id(sym).revenue] })
        .to eq([[20, 0], [50, 0]])
    end

    it 'raises ATCo revenue to 30 in Brown phase' do
      company = game.company_by_id('ATCo')
      expect(company.revenue).to eq(10)

      advance_to_phase('D')
      expect(company.revenue).to eq(30)
    end

    it 'closes DALi in Brown phase' do
      advance_to_phase('C')
      expect(game.company_by_id('DALi')).not_to be_closed

      advance_to_phase('D')
      expect(game.company_by_id('DALi')).to be_closed
    end

    it 'adds 10 per port visited to routes of the corporation owning DALi' do
      route = double(corporation: corporation)
      stops = %w[B21 D25 L15 L15 M12].map { |id| double(hex: game.hex_by_id(id)) }
      expect(game.hex_bonus_revenue(route, stops)).to eq(0)

      transfer(game.company_by_id('DALi'), corporation)
      expect(game.hex_bonus_revenue(route, stops)).to eq(30)
    end

    it 'keeps the 2P train out of the depot' do
      expect(game.depot.upcoming.map(&:name)).not_to include('2P')
      expect(game.depot.depot_trains.map(&:name)).not_to include('2P')
    end

    it 'turns 2PT held by a corporation into a permanent extra 2P train in Brown phase' do
      company = game.company_by_id('2PT')
      transfer(company, corporation)
      advance_to_phase('C')
      expect(corporation.trains).to be_empty

      advance_to_phase('D')
      train = corporation.trains.first
      expect(company).to be_closed
      expect(train.name).to eq('2P')
      expect(train.rusts_on).to be_nil
      expect(train.extra).to be(true)
      expect(train.buyable).to be(false)
      expect(game.num_corp_trains(corporation)).to eq(0)
    end

    it 'turns 2PT bought by a corporation during Brown phase into the 2P train' do
      advance_to_phase('D')
      company = game.company_by_id('2PT')
      transfer(company, player)
      sell_to_corporation(company)

      expect(company).to be_closed
      expect(corporation.trains.map(&:name)).to eq(['2P'])
    end

    it 'leaves 2PT held by a player unchanged in Brown phase' do
      transfer(game.company_by_id('2PT'), player)
      advance_to_phase('D')

      expect(game.company_by_id('2PT')).not_to be_closed
    end

    it 'reserves a 3T when a player buys 3TR and delivers it when sold to a corporation' do
      pass_all
      advance_to_phase('B')
      company = buy_in_stock_round('3TR')

      expect(game.reserved_train.name).to eq('3T')
      expect(upcoming_count('3T')).to eq(3)

      sell_to_corporation(company)
      expect(company).to be_closed
      expect(game.reserved_train).to be_nil
      expect(corporation.trains.map(&:name)).to eq(['3T'])
      expect(corporation.cash).to eq(0)
    end

    it 'reserves a 3+1 when no 3T is left' do
      pass_all
      advance_to_phase('B')
      game.depot.upcoming.select { |train| train.name == '3T' }.each { |train| game.depot.remove_train(train) }
      buy_in_stock_round('3TR')

      expect(game.reserved_train.name).to eq('3+1')
      expect(upcoming_count('3+1')).to eq(2)
    end

    it 'holds a reserved 3+1 for the corporation until its phase arrives, without changing phase' do
      pass_all
      advance_to_phase('B')
      game.depot.upcoming.select { |train| train.name == '3T' }.each { |train| game.depot.remove_train(train) }
      company = buy_in_stock_round('3TR')
      reserved = game.reserved_train
      sell_to_corporation(company)

      expect(game.phase.name).to eq('B')
      expect(company).not_to be_closed
      expect(company.owner).to eq(corporation)
      expect(corporation.trains).to be_empty

      advance_to_phase('C')
      expect(corporation.trains).to be_empty

      advance_to_phase('D')
      expect(company).to be_closed
      expect(corporation.trains).to eq([reserved])
    end

    it 'does not change phase when the reserved train is delivered' do
      pass_all
      advance_to_phase('B')
      company = buy_in_stock_round('3TR')
      sell_to_corporation(company)

      expect(game.phase.name).to eq('B')
    end

    def float_corporation
      until corporation.floated?
        share = corporation.shares_of(corporation).reject(&:president).first
        game.process_action(Engine::Action::BuyShares.new(game.current_entity, shares: share, share_price: share.price))
      end
    end

    def operate_with_full_train_limit
      pass_all
      advance_to_phase('B')
      company = buy_in_stock_round('3TR')
      game.players.each { |p| game.bank.spend(500, p) }
      par_price = game.stock_market.par_prices.find { |price| price.price == 67 }
      game.process_action(Engine::Action::Par.new(game.current_entity, corporation: corporation, share_price: par_price))
      float_corporation
      game.process_action(Engine::Action::Pass.new(game.current_entity)) until game.round.is_a?(Engine::Round::Operating)
      4.times { game.buy_train(corporation, game.depot.upcoming.first, :free) }
      company
    end

    def expect_immediate_discard(company)
      game.process_action(Engine::Action::BuyCompany.new(corporation, company: company, price: company.value))

      expect(corporation.trains.size).to eq(5)
      expect(game.round.active_step).to be_a(Engine::Step::DiscardTrain)
      expect(game.round.active_step.actions(corporation)).to eq(%w[discard_train])
    end

    it 'makes a corporation pushed over its train limit by 3TR at the start of its turn discard immediately' do
      company = operate_with_full_train_limit
      expect(game.round.active_step).to be_a(Engine::Step::Track)

      expect_immediate_discard(company)
    end

    it 'makes a corporation pushed over its train limit by 3TR at the end of its turn discard immediately' do
      company = operate_with_full_train_limit
      game.process_action(Engine::Action::Pass.new(corporation))
      expect(game.round.active_step).to be_a(Engine::Step::BuyCompany)
      expect(game.round.active_step).to eq(game.round.steps.last)

      expect_immediate_discard(company)
    end

    it 'closes 3TR in Brown phase if no player bought it' do
      advance_to_phase('D')

      expect(game.company_by_id('3TR')).to be_closed
    end

    it 'keeps 3TR held by a player open in Brown phase' do
      pass_all
      advance_to_phase('B')
      buy_in_stock_round('3TR')
      advance_to_phase('D')

      expect(game.company_by_id('3TR')).not_to be_closed
    end

    it 'closes 3TR when its reserved train rusts' do
      pass_all
      advance_to_phase('B')
      company = buy_in_stock_round('3TR')
      reserved = game.reserved_train
      rusting = game.depot.trains.find { |train| train.name == '2D+2' }
      game.rust_trains!(rusting, corporation)

      expect(reserved.rusted).to be(true)
      expect(company).to be_closed
      expect(game.reserved_train).to be_nil
    end

    it 'lets corporations buy privates in operating rounds' do
      expect(described_class::PHASES.map { |phase| phase[:status] }.uniq).to eq([%w[can_buy_companies]])
    end
  end

  describe '4E express trains' do
    let(:express) { game.depot.trains.find { |train| train.name == '4E' } }
    let(:city) { game.hex_by_id('B21').tile.cities.first }
    let(:offboard) { game.hex_by_id('A22').tile.offboards.first }
    let(:other_offboard) { game.hex_by_id('B19').tile.offboards.first }
    let(:town) { Engine::Tile.for('3').towns.first }

    def route_through(stops, train = express)
      double(train: train, phase: game.phase, visited_stops: stops)
    end

    it 'skips towns' do
      stops = [city, town, offboard]

      expect { game.check_distance(route_through(stops), stops, express) }.not_to raise_error
    end

    it 'counts at most 4 cities or offboards' do
      stops = [city, offboard, other_offboard, game.hex_by_id('D31').tile.offboards.first,
               game.hex_by_id('P3').tile.offboards.first]

      expect { game.check_distance(route_through(stops), stops, express) }.to raise_error(Engine::GameError)
    end

    it 'must start and end in a city or offboard' do
      [[city, town], [town, city, offboard]].each do |stops|
        expect { game.check_distance(route_through(stops), stops, express) }
          .to raise_error(Engine::GameError, /must start and end in a city or offboard/)
      end
    end

    it 'does not restrict the ends of other trains' do
      train = game.depot.trains.find { |t| t.name == '3T' }
      stops = [city, town]

      expect { game.check_distance(route_through(stops, train), stops, train) }.not_to raise_error
    end

    it 'doubles the first and last stops' do
      stops = [city, town, offboard]
      ends = city.route_revenue(game.phase, express) + offboard.route_revenue(game.phase, express)

      expect(ends).to be_positive
      expect(game.express_end_revenue(route_through(stops))).to eq(ends)
    end

    it 'does not double stops for other trains' do
      train = game.depot.trains.find { |t| t.name == '5T' }

      expect(game.express_end_revenue(route_through([city, offboard], train))).to eq(0)
    end
  end

  describe 'n+m and nD+m trains' do
    let(:cities) do
      [game.hex_by_id('B21').tile.cities.first] +
        %w[A22 B19 D31 P3].map { |id| game.hex_by_id(id).tile.offboards.first }
    end
    let(:towns) { Array.new(4) { Engine::Tile.for('3').towns.first } }

    def train(name)
      game.depot.trains.find { |t| t.name == name }
    end

    def check(name, stops)
      game.check_distance(double(train: train(name)), stops, train(name))
    end

    it 'allows at most n cities or offboards' do
      { '2+2' => 2, '2+2W' => 2, '3+1' => 3, '2D+2' => 2, '3D+3' => 3 }.each do |name, majors|
        expect { check(name, cities.take(majors)) }.not_to raise_error
        expect { check(name, cities.take(majors + 1)) }.to raise_error(Engine::GameError), name
      end
    end

    it 'fills the remaining stops with towns, which may also use the city slots' do
      expect { check('2+2', cities.take(2) + towns.take(2)) }.not_to raise_error
      expect { check('2+2', cities.take(1) + towns.take(3)) }.not_to raise_error
      expect { check('3+1', cities.take(3) + towns.take(1)) }.not_to raise_error
      expect { check('2+2', cities.take(2) + towns.take(3)) }.to raise_error(Engine::GameError)
    end

    it 'doubles cities and offboards on nD+m trains, but not towns' do
      %w[2D+2 3D+3].each do |name|
        expect(cities.map { |stop| stop.revenue_multiplier(train(name)) }.uniq).to eq([2])
        expect(towns.first.revenue_multiplier(train(name))).to eq(1)
      end
      expect(cities.first.revenue_multiplier(train('2+2'))).to eq(1)
    end
  end

  describe 'home station' do
    let(:corporation) { game.corporation_by_id('ENR') }
    let(:home) { game.hex_by_id('B21').tile.cities.first }
    let(:elsewhere) { game.hex_by_id('A22').tile.offboards.first }

    def route_through(stops)
      double(corporation: corporation, visited_stops: stops)
    end

    before { home.place_token(corporation, corporation.tokens.first, free: true) }

    it 'requires at least one train to run to or through the home station' do
      expect { game.check_home_station([route_through([elsewhere, home]), route_through([elsewhere])]) }
        .not_to raise_error
      expect { game.check_home_station([route_through([elsewhere])]) }
        .to raise_error(Engine::GameError, /home station/)
    end

    it 'accepts having no routes' do
      expect { game.check_home_station([]) }.not_to raise_error
    end

    it 'does not flag individual routes while they are being drafted' do
      expect { game.check_route_combination([route_through([elsewhere])]) }.not_to raise_error
    end

    it 'does not flag the combined routes while they are being drafted' do
      route = route_through([elsewhere])
      allow(route).to receive(:revenue).and_return(20)

      expect(game.routes_revenue([route])).to eq(20)
    end

    it 'makes the auto-router skip route combinations that miss the home station' do
      router = Engine::AutoRouter.new(game)
      routes = [route_through([elsewhere]), route_through([elsewhere, home])].map do |route|
        allow(route).to receive_messages(clear_cache!: nil, 'routes=': nil, revenue: 20)
        route
      end

      expect(router.real_revenue(routes.take(1))).to eq(-1)
      expect(router.real_revenue(routes)).to eq(40)
    end

    it 'rejects submitted routes that miss the home station' do
      step = Engine::Game::G1892CT::Step::Route.new(game, game.round)
      action = double(routes: [route_through([elsewhere])])

      expect { step.process_run_routes(action) }.to raise_error(Engine::GameError, /home station/)
    end
  end

  describe 'stock market' do
    let(:corporation) { double(share_price: double(price: 100)) }
    let(:step) { Engine::Game::G1892CT::Step::Dividend.new(game, game.round) }

    it 'moves left on no revenue or a withhold' do
      expect(step.share_price_change(corporation, 0)).to eq(share_direction: :left, share_times: 1)
    end

    it 'does not move on dividends below the market value' do
      expect(step.share_price_change(corporation, 99)).to eq({})
    end

    it 'moves right once on dividends of at least the market value and below twice it' do
      [100, 199].each do |dividends|
        expect(step.share_price_change(corporation, dividends)).to eq(share_direction: :right, share_times: 1)
      end
    end

    it 'moves right twice on dividends of at least twice the market value' do
      [200, 500].each do |dividends|
        expect(step.share_price_change(corporation, dividends)).to eq(share_direction: :right, share_times: 2)
      end
    end

    it 'uses the 1892CT dividend step in operating rounds' do
      round = game.operating_round(1)

      expect(round.steps.map(&:class)).to include(Engine::Game::G1892CT::Step::Dividend)
      expect(round.steps.map(&:class)).not_to include(Engine::Step::Dividend)
    end

    it 'floats corporations at 50% with incremental capitalization' do
      expect(game.corporations.map(&:float_percent).uniq).to eq([50])
      expect(game.corporations.map(&:capitalization).uniq).to eq([:incremental])
    end

    it 'lets a player hold 100% of a corporation' do
      expect(game.corporations.map(&:max_ownership_percent).uniq).to eq([100])
      expect(game.corporations.first.holding_ok?(game.players.first, 100)).to be(true)
    end

    it 'has an unlimited bank' do
      expect(game.unlimited_bank?).to be(true)
      game.bank.spend(1_000_000, game.players.first)

      expect(game.exception).to be_nil
      expect(game.bank.broken?).to be(false)
    end

    it 'requires selling before buying' do
      expect(described_class::SELL_BUY_ORDER).to eq(:sell_buy)
    end
  end

  describe 'multiple buy zone' do
    let(:corporation) { game.corporation_by_id('ENR') }
    let(:president) { game.current_entity }

    def step
      game.round.active_step
    end

    def next_share
      corporation.shares_of(corporation).reject(&:president).first
    end

    def can_buy_next_share?(entity)
      step.can_buy?(entity, next_share.to_bundle)
    end

    def buy_next_share
      share = next_share
      game.process_action(Engine::Action::BuyShares.new(game.current_entity, shares: share, share_price: share.price))
    end

    def pass
      game.process_action(Engine::Action::Pass.new(game.current_entity))
    end

    before do
      pass_all
      game.players.each { |p| game.bank.spend(500, p) }
      par_price = game.stock_market.par_prices.find { |price| price.price == 67 }
      game.process_action(Engine::Action::Par.new(president, corporation: corporation, share_price: par_price))
      game.stock_market.move(corporation, [6, 0], force: true)
    end

    def other_player_turns
      game.players.size - 1
    end

    it 'uses the 1892CT buy/sell/par step in stock rounds' do
      expect(step).to be_a(Engine::Game::G1892CT::Step::BuySellParShares)
    end

    it 'lets other players buy only one share per turn' do
      other = game.current_entity
      expect(other).not_to eq(president)
      buy_next_share

      expect(game.current_entity).not_to eq(other)
    end

    it 'lets the president buy two shares per turn' do
      other_player_turns.times { pass }
      expect(game.current_entity).to eq(president)

      buy_next_share
      expect(game.current_entity).to eq(president)
      expect(can_buy_next_share?(president)).to be(true)

      buy_next_share
      expect(game.current_entity).not_to eq(president)
    end

    it 'moves up twice on sell out in the multiple buy zone' do
      game.sold_out_stock_movement(corporation)

      expect(corporation.share_price.coordinates).to eq([4, 0])
    end

    it 'moves up once on sell out outside the multiple buy zone' do
      game.stock_market.move(corporation, [3, 3], force: true)
      game.sold_out_stock_movement(corporation)

      expect(corporation.share_price.coordinates).to eq([2, 3])
    end
  end

  describe 'corporation availability' do
    def parrable_syms
      game.corporations.select { |corporation| game.can_par?(corporation, game.players.first) }.map(&:id)
    end

    {
      'A' => %w[ENR DHR JJR],
      'B' => %w[ENR DHR JJR ER TSL],
      'D' => %w[ENR DHR JJR ER TSL HJZ JVR],
      'G' => %w[ENR DHR JJR ER TSL HJZ JVR PR],
    }.each do |phase, syms|
      it "makes #{syms.join(', ')} available to start in phase #{phase}" do
        advance_to_phase(phase)

        expect(parrable_syms).to match_array(syms)
      end
    end

    it 'does not allow starting a corporation twice' do
      pass_all
      game.players.each { |p| game.bank.spend(500, p) }
      corporation = game.corporation_by_id('ENR')
      par_price = game.stock_market.par_prices.find { |price| price.price == 67 }
      game.process_action(Engine::Action::Par.new(game.current_entity, corporation: corporation, share_price: par_price))

      expect(parrable_syms).not_to include('ENR')
    end

    it 'rejects starting a corporation before its phase' do
      pass_all
      par_price = game.stock_market.par_prices.first
      action = Engine::Action::Par.new(game.current_entity, corporation: game.corporation_by_id('ER'), share_price: par_price)

      game.process_action(action)

      expect(game.exception).to be_a(Engine::GameError)
    end
  end

  describe 'operating round' do
    let(:corporation) { game.corporation_by_id('ENR') }
    let(:first_build) { game.hex_by_id('B21') }

    it 'runs track, routes, trains and then redeem in each corporation turn' do
      steps = game.operating_round(1).steps.map(&:class)

      expect(steps).to include(Engine::Game::G1892CT::Step::Track, Engine::Game::G1892CT::Step::RedeemShares)
      expect(steps.index(Engine::Game::G1892CT::Step::RedeemShares)).to eq(steps.index(Engine::Step::BuyTrain) + 1)
    end

    it 'allows two builds, only one of which may be an upgrade' do
      expect(game.tile_lays(corporation)).to eq([{ lay: true, upgrade: true }, { lay: true, upgrade: :not_if_upgraded }])
    end

    describe 'second build' do
      let(:step) { Engine::Game::G1892CT::Step::Track.new(game, double(laid_hexes: [first_build])) }

      it 'may be on the same hex as the first' do
        expect(step.adjacent_to_first_build?(first_build)).to be(true)
      end

      it 'may be adjacent to the first' do
        expect(step.adjacent_to_first_build?(first_build.all_neighbors.values.first)).to be(true)
      end

      it 'may not be away from the first' do
        far = game.hexes.find { |hex| hex != first_build && !first_build.all_neighbors.value?(hex) }

        expect(step.adjacent_to_first_build?(far)).to be(false)
        expect(step.available_hex(corporation, far)).to be_nil
      end

      it 'is unrestricted for the first build' do
        step = Engine::Game::G1892CT::Step::Track.new(game, double(laid_hexes: []))

        expect(step.adjacent_to_first_build?(game.hexes.last)).to be(true)
      end
    end

    describe 'redeem' do
      before do
        game.par_corporation(corporation, game.stock_market.par_prices.find { |price| price.price == 67 })
        corporation.ipoed = true
        2.times do
          share = corporation.shares_of(corporation).reject(&:president).first
          game.share_pool.transfer_shares(share.to_bundle, game.share_pool)
        end
      end

      it 'offers a single share from the bank pool at CMV' do
        game.bank.spend(200, corporation)
        bundles = game.redeemable_shares(corporation)

        expect(bundles.map(&:num_shares)).to eq([1])
        expect(bundles.first.owner).to eq(game.share_pool)
        expect(bundles.first.price).to eq(67)
      end

      it 'offers nothing the corporation cannot afford' do
        game.bank.spend(66, corporation)

        expect(game.redeemable_shares(corporation)).to be_empty
      end

      it 'ends the redeem step after one share' do
        game.bank.spend(200, corporation)
        step = Engine::Game::G1892CT::Step::RedeemShares.new(game, game.round)
        allow(step).to receive(:current_entity).and_return(corporation)
        expect(step.actions(corporation)).to include('buy_shares')

        bundle = game.redeemable_shares(corporation).first
        step.process_buy_shares(Engine::Action::BuyShares.new(corporation, shares: bundle.shares, share_price: bundle.price))

        expect(step.passed?).to be(true)
        expect(game.share_pool.shares_of(corporation).size).to eq(1)
        expect(corporation.cash).to eq(133)
      end
    end
  end
end
