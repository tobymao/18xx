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

  def pass_turn
    game.process_action(Engine::Action::Pass.new(game.current_entity))
  end

  def pass_until_round(klass)
    until game.round.is_a?(klass)
      pass_turn
      raise game.exception if game.exception
    end
  end

  def pass_bidding
    pass_turn while game.round.active_step.is_a?(Engine::Game::G1892CT::Step::AuctionBid)
  end

  def place_company(sym, price: nil)
    company = game.company_by_id(sym)
    game.process_action(Engine::Action::Bid.new(game.current_entity, company: company, price: price || company.value))
    company
  end

  def start_in_stock_round(corporation, par: 67)
    share_price = game.stock_market.par_prices.find { |price| price.price == par }
    price = game.round_up_to_bid_multiple(par * 2)
    game.process_action(Engine::Action::Bid.new(game.current_entity, corporation: corporation, price: price))
    game.close_auctions!
    game.start_corporation!(game.pending_presidents_shares.first, share_price)
    game.start_investor!(corporation, 0)
  end

  describe 'investor privates' do
    it 'creates one investor private per railway corporation' do
      investors = game.companies.select { |company| game.investor?(company) }
      railways = game.corporations.reject { |corporation| corporation == game.bom }

      expect(investors.size).to eq(railways.size)
      expect(investors.map { |company| game.investor_corporation(company) }).to match_array(railways)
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
      step = game.round.active_step
      placeable = game.companies.select { |company| step.can_bid_company?(game.current_entity, company) }
      expect(placeable.map(&:sym)).to match_array(%w[ATCo CTCo PhSN 2PT])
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

  describe 'loan round' do
    def step
      game.round.active_step
    end

    def take_loans(count)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: count.to_s))
    end

    let(:players) { game.players.dup }

    it 'starts with 50 loans of 100 L in the BoM at a 5% prime rate' do
      expect(game.loan_pool.size).to eq(50)
      expect(game.loan_value).to eq(100)
      expect(game.prime_rate).to eq(5)
    end

    it 'offers up to 5 loans, paid by the bank' do
      expect(step.choices.keys).to eq(%w[1 2 3 4 5])

      take_loans(3)

      expect(players[0].loans.size).to eq(3)
      expect(players[0].cash).to eq(500)
      expect(game.loan_pool.size).to eq(47)
      expect(game.log.last.message).to eq('a takes 3 loans from the BoM and receives 300 L')
      expect(game.current_entity).to eq(players[1])
    end

    it 'limits the choices to the loans remaining in the table' do
      game.loan_pool.pop(47)

      expect(step.choices.keys).to eq(%w[1 2 3])
    end

    it 'only allows passing when no loans remain' do
      game.loan_pool.clear

      expect(step.actions(game.current_entity)).to eq(%w[pass])
    end

    it 'rejects more loans than offered' do
      take_loans(6)

      expect(game.exception).to be_a(Engine::GameError)
    end

    it 'sets the prime rate from the bucket holding the last loan taken' do
      take_loans(4)
      expect(game.prime_rate).to eq(5)

      take_loans(1)
      expect(game.prime_rate).to eq(10)

      game.loan_pool.pop(19)
      expect(game.prime_rate).to eq(30)

      game.loan_pool.clear
      expect(game.prime_rate).to eq(50)
    end

    it 'summarises the loan table for the BoM' do
      expect(game.prime_rate_changes).to eq([[:taken, 5, 10]])
      expect(game.loan_table_rows).to eq(
        [[5, 4, 4], [10, 4, 4], [15, 6, 6], [20, 6, 6], [30, 5, 5], [40, 5, 5], [50, 20, 20]]
      )

      take_loans(5)

      expect(game.bom_loans_taken).to eq(5)
      expect(game.prime_rate_changes).to eq([[:repaid, 1, 5], [:taken, 4, 15]])
      expect(game.loan_table_rows).to eq(
        [[5, 0, 4], [10, 3, 4], [15, 6, 6], [20, 6, 6], [30, 5, 5], [40, 5, 5], [50, 20, 20]]
      )

      game.loan_pool.clear

      expect(game.prime_rate_changes).to eq([[:repaid, 20, 40]])
      expect(game.loan_table_rows).to eq(
        [[5, 0, 4], [10, 0, 4], [15, 0, 6], [20, 0, 6], [30, 0, 5], [40, 0, 5], [50, 0, 20]]
      )
    end

    it 'keeps player loans out of the corporate loan views' do
      take_loans(5)

      expect(game.total_loans).to eq(0)
      expect(game.send(:interest_rate)).to be_nil
    end

    it 'caps the loans a player may hold by phase colour' do
      expect(game.voluntary_loan_limit).to eq(5)
      take_loans(3)
      pass_turn
      pass_turn
      expect(step.choices.keys).to eq(%w[1 2])

      take_loans(2)
      expect(step.actions(players[0])).to eq([])
      pass_turn
      pass_turn
      expect(step.actions(players[0])).to eq(%w[pass])
    end

    it 'raises and lowers the loan cap with the phase' do
      { 'B' => 7, 'D' => 8, 'F' => 5, 'G' => 10 }.each do |phase, limit|
        advance_to_phase(phase)
        expect(game.voluntary_loan_limit).to eq(limit)
      end
    end

    it 'keeps loans held above a lowered cap but offers no more' do
      advance_to_phase('D')
      take_loans(5)
      pass_turn
      pass_turn
      take_loans(3)
      advance_to_phase('F')

      expect(players[0].loans.size).to eq(8)
      expect(game.player_card_rows(players[0])).to eq(['Loans 8/5', '15%+7%=22%'])
      pass_turn
      pass_turn
      expect(step.actions(players[0])).to eq(%w[pass])
    end

    it 'warns the priority deal holder until they take a loan' do
      expect(step.choice_explanation.first).to start_with('Warning: you hold the Priority Deal')

      pass_turn
      expect(step.choice_explanation).to be_nil
    end

    it 'keeps the priority deal while only other players take loans' do
      pass_turn
      take_loans(1)
      take_loans(2)
      expect(game.send(:priority_deal_player)).to eq(players[0])
      expect(step.choice_explanation.first).to start_with('Warning')

      pass_all

      expect(game.round).to be_a(Engine::Round::Stock)
      expect(game.players).to eq(players)
    end

    it 'moves the priority deal once its holder takes a loan' do
      take_loans(1)
      expect(game.send(:priority_deal_player)).to eq(players[1])

      take_loans(1)
      expect(game.send(:priority_deal_player)).to eq(players[2])

      pass_all

      expect(game.round).to be_a(Engine::Round::Stock)
      expect(game.players).to eq([players[2], players[0], players[1]])
      expect(game.current_entity).to eq(players[2])
    end

    it 'shows the corporations and privates available in the upcoming stock round' do
      expect(game.round.g1892ct_view).to eq(:loan_round)
      expect(game.buyable_bank_owned_companies.map(&:sym)).to match_array(%w[ATCo CTCo PhSN 2PT])
      expect(game.stock_round_corporations)
        .to match_array(game.corporations.select { |c| c.ipoed || game.corporation_available?(c) })
      expect(game.stock_round_corporations).to include(game.bom)
    end

    it 'sets the margin from the number of loans a player holds' do
      margins = (0..12).map { |count| game.loan_margin(count) }

      expect(margins).to eq([0, 0, 0, 2, 2, 4, 4, 4, 7, 7, 7, 10, 10])
      expect(game.loan_margin_rows).to eq([[1, 2, 0], [3, 4, 2], [5, 7, 4], [8, 10, 7], [11, nil, 10]])
      expect(game.player_loan_limit).to eq(10)
    end

    it 'charges every loan of a player the prime rate plus their margin' do
      expect(game.player_card_rows(players[0])).to eq(['Loans 0/5', '5%+0%=5%'])

      take_loans(3)

      expect(game.prime_rate).to eq(5)
      expect(game.player_interest_rate(players[0])).to eq(7)
      expect(game.player_card_rows(players[0])).to eq(['Loans 3/5', '5%+2%=7%'])
    end

    it 'shows ipoed corporations regardless of phase colour' do
      corporation = game.corporations.reject { |c| game.corporation_available?(c) }.first
      corporation.ipoed = true

      expect(game.stock_round_corporations).to include(corporation)
    end

    it 'continues until all players pass in sequence' do
      pass_turn
      take_loans(1)
      pass_turn
      pass_turn
      expect(game.round).to be_a(Engine::Game::G1892CT::Round::Loan)

      pass_turn
      expect(game.round).to be_a(Engine::Round::Stock)
    end
  end

  describe 'round sequence' do
    it 'starts with a loan round in player order' do
      expect(game.round).to be_a(Engine::Game::G1892CT::Round::Loan)

      game.players.each do |player|
        expect(game.current_entity).to eq(player)
        expect(game.round.active_step.actions(player)).to eq(%w[choose pass])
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

    it 'loops back to the loan round after an auction round in which items were auctioned' do
      pass_all
      place_company('ATCo')
      pass_until_round(Engine::Game::G1892CT::Round::Loan)

      messages = game.log.map(&:message)
      auction_round = messages.index('-- Auction Round 1 --')
      expect(messages[auction_round - 1]).to eq('b has priority deal')
      expect(messages[auction_round + 1, 3]).to eq(['b passes', 'c passes', 'a passes'])
      expect(messages[auction_round + 4]).to eq('a wins Alexandria Tramway Company for 50 L')
      expect(messages[auction_round + 5])
        .to eq('Items were auctioned in the Auction Round => Loan Round')
      expect(messages[auction_round + 6]).to eq('-- Loan Round 1 --')
      expect(game.turn).to eq(1)
    end

    it 'runs the operating rounds after an auction round with no items' do
      pass_all
      place_company('ATCo')
      pass_until_round(Engine::Game::G1892CT::Round::Loan)
      pass_turn until game.turn == 2

      messages = game.log.map(&:message)
      auction_round = messages.rindex('-- Auction Round 1 --')
      expect(messages.index('-- Auction Round 1 --')).to be < auction_round
      expect(messages[auction_round + 1])
        .to eq('No items were auctioned in the Auction Round => Operating Rounds')
      expect(messages[auction_round + 2]).to eq('-- Operating Round 1.1 (of 2) --')
    end

    it 'runs two operating rounds in every phase' do
      expect(described_class::PHASES.map { |phase| phase[:operating_rounds] }.uniq).to eq([2])
    end

    it 'runs a bank round after the operating rounds, then a loan round starting with the priority deal' do
      pass_all
      place_company('ATCo')
      pass_until_round(Engine::Game::G1892CT::Round::Loan)
      pass_turn until game.turn == 2

      messages = game.log.map(&:message)
      bank_round = messages.index('-- Bank Round 1 --')
      expect(messages.index('-- Operating Round 1.2 (of 2) --')).to be < bank_round
      expect(messages[bank_round + 1]).to eq('BoM collected 0 L interest and pays a dividend of 0 L (0 L per share)')
      expect(messages[bank_round + 2]).to eq("BoM's share price moves down from 90 L to 82 L")
      expect(messages[bank_round + 3]).to eq('-- Loan Round 2 --')
      expect(game.players.first.history.map(&:round_name)).to include('BR')
      expect(round_name).to eq('Loan')
      expect(game.turn).to eq(2)
      expect(game.current_entity.name).to eq('b')
    end

    describe 'end of game' do
      def reach_second_loan_round
        pass_all
        place_company('ATCo')
        pass_until_round(Engine::Game::G1892CT::Round::Loan)
        pass_turn until game.turn == 2
      end

      it 'is not triggered before the I phase' do
        reach_second_loan_round
        advance_to_phase('H')
        pass_turn

        expect(game.game_ending_description).to be_nil
      end

      it 'ends after the Bank Round of the Game Round following the first I train' do
        reach_second_loan_round
        advance_to_phase('I')
        pass_turn

        expect(game.game_ending_description).to eq('First I train was purchased : Game ends after BR 3')

        until game.finished
          pass_turn
          raise game.exception if game.exception
        end

        messages = game.log.map(&:message)
        expect(messages).to include('-- Bank Round 2 --', '-- Loan Round 3 --', '-- Bank Round 3 --')
        expect(messages).not_to include('-- Loan Round 4 --')
        expect(messages.rindex('-- Bank Round 3 --')).to be > messages.rindex('-- Operating Round 3.2 (of 2) --')
        expect(game.turn).to eq(3)
        expect(game.game_end_reason).to eq(:final_phase)
        expect(game.game_ending_description).to eq('First I train was purchased')
      end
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
      company = place_company(sym)
      game.close_auctions!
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
      start_in_stock_round(corporation)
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

    it 'floats railway corporations at 50% with incremental capitalization' do
      railways = game.corporations.reject { |c| c == game.bom }
      expect(railways.map(&:float_percent).uniq).to eq([50])
      expect(railways.map(&:capitalization).uniq).to eq([:incremental])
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
      president
      start_in_stock_round(corporation)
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
      start_in_stock_round(game.corporation_by_id('ENR'))

      expect(parrable_syms).not_to include('ENR')
    end

    it 'rejects starting a corporation before its phase' do
      pass_all
      action = Engine::Action::Bid.new(game.current_entity, corporation: game.corporation_by_id('ER'), price: 200)

      game.process_action(action)

      expect(game.exception).to be_a(Engine::GameError)
    end
  end

  describe 'bank of money' do
    let(:bom) { game.bom }
    let(:player) { game.players.first }

    def buy_bom_share
      share = bom.shares_of(bom).first
      game.process_action(Engine::Action::BuyShares.new(game.current_entity, shares: share, share_price: share.price))
    end

    def give_bom_shares(count)
      game.share_pool.transfer_shares(Engine::ShareBundle.new(bom.shares_of(bom).first(count)), player,
                                      allow_president_change: false)
    end

    def sell_bom_shares(count)
      bundle = game.sellable_bundles(player, bom).find { |b| b.num_shares == count }
      game.process_action(Engine::Action::SellShares.new(
        player, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent
      ))
    end

    def advance_to_next_stock_round
      pass_until_round(Engine::Game::G1892CT::Round::Loan)
      pass_until_round(Engine::Round::Stock)
    end

    it 'is shown apart from the railways in the stock round, with its shares buyable' do
      pass_until_round(Engine::Round::Stock)
      step = game.round.active_step

      expect(game.round.g1892ct_view).to eq(:stock_round)
      expect(game.corporation_available?(bom)).to be(true)
      expect(step.visible_corporations).not_to include(bom)
      expect(step.visible_corporations).to include(game.corporation_by_id('ENR'))
      expect(step.can_buy?(game.current_entity, bom.shares_of(bom).first.to_bundle)).to be(true)
    end

    before { pass_all }

    it 'starts on the top row at 90 with its 10 shares in its treasury and no map presence' do
      expect(bom.share_price.coordinates).to eq([0, 0])
      expect(bom.share_price.price).to eq(90)
      expect(bom.num_treasury_shares).to eq(10)
      expect(bom.tokens).to be_empty
      expect(bom.owner).to be_nil
      expect(bom.floated?).to be(false)
      expect(game.companies.map(&:sym)).not_to include('INV-BoM')
    end

    it 'sells treasury shares at CMV to the bank without a president' do
      buyer = game.current_entity
      cash = buyer.cash

      buy_bom_share

      expect(game.exception).to be_nil
      expect(buyer.cash).to eq(cash - 90)
      expect(buyer.percent_of(bom)).to eq(10)
      expect(bom.cash).to eq(0)
      expect(bom.owner).to be_nil
      expect(game.log.last.message).to eq("#{buyer.name} buys a 10% share of BoM from the Treasury for 90 L")
    end

    it 'cannot be auctioned' do
      give_bom_shares(7)

      expect(game.auctionable_presidents_share?(bom)).to be(false)
      expect(game.auctionable_share?(bom, game.players.last)).to be(false)
    end

    it 'takes sold shares back into its treasury at CMV, beyond the pool limit, without moving its CMV' do
      give_bom_shares(7)
      advance_to_next_stock_round
      pass_turn until game.current_entity == player
      cash = player.cash
      share_price = bom.share_price
      proceeds = share_price.price * 7

      sell_bom_shares(7)

      expect(game.exception).to be_nil
      expect(player.cash).to eq(cash + proceeds)
      expect(bom.num_treasury_shares).to eq(10)
      expect(game.share_pool.percent_of(bom)).to eq(0)
      expect(bom.share_price).to eq(share_price)
      expect(bom.owner).to be_nil
      expect(game.log.last.message)
        .to eq("#{player.name} sells 70% of BoM to the Treasury and receives #{game.format_currency(proceeds)}")
    end

    it 'moves right once or twice on revenue, and left on revenue below half its CMV' do
      game.move_bom!(180)
      expect(bom.share_price.price).to eq(109)

      game.move_bom!(109)
      expect(bom.share_price.price).to eq(115)

      game.move_bom!(58)
      expect(bom.share_price.price).to eq(115)

      game.move_bom!(57)
      expect(bom.share_price.price).to eq(109)
      expect(bom.par_price.price).to eq(109)
    end

    it 'moves around the market like a regular corporation' do
      game.move_bom!(0)
      expect(bom.share_price.coordinates).to eq([1, 0])

      game.stock_market.move(bom, [1, 13])
      game.move_bom!(10_000)
      expect(bom.share_price.coordinates).to eq([0, 13])

      game.move_bom!(10_000)
      expect(bom.share_price.coordinates).to eq([0, 13])
    end

    it 'moves along a row in the middle of the market' do
      game.stock_market.move(bom, [3, 5])
      game.move_bom!(100)
      expect(bom.share_price.coordinates).to eq([3, 6])
      expect(bom.par_price.price).to eq(108)

      game.stock_market.move(bom, [3, 5])
      game.move_bom!(200)
      expect(bom.share_price.coordinates).to eq([3, 7])

      game.stock_market.move(bom, [3, 5])
      game.move_bom!(50)
      expect(bom.share_price.coordinates).to eq([3, 5])

      game.move_bom!(49)
      expect(bom.share_price.coordinates).to eq([3, 4])
      expect(game.log.last.message).to eq("BoM's share price moves left from 100 L to 93 L")
    end

    it 'moves down from the left edge of a row in the middle of the market' do
      game.stock_market.move(bom, [5, 0])
      game.move_bom!(0)

      expect(bom.share_price.coordinates).to eq([6, 0])
    end

    it 'moves left along the bottom row and stays in its bottom-left corner' do
      game.stock_market.move(bom, [10, 2])
      game.move_bom!(0)
      expect(bom.share_price.coordinates).to eq([10, 1])

      game.move_bom!(0)
      expect(bom.share_price.coordinates).to eq([10, 0])

      game.move_bom!(0)
      expect(bom.share_price.coordinates).to eq([10, 0])
    end

    it 'moves up from the right end of the bottom row' do
      game.stock_market.move(bom, [10, 4])
      game.move_bom!(50)
      expect(bom.share_price.coordinates).to eq([9, 4])

      game.stock_market.move(bom, [10, 3])
      game.move_bom!(80)
      expect(bom.share_price.coordinates).to eq([9, 4])
    end

    it 'does not rise when sold out' do
      expect(game.sold_out_increase?(bom)).to be(false)
      expect(game.sold_out_increase?(game.corporation_by_id('ENR'))).to be(true)
    end

    it 'does not end the game at the right edge of the market' do
      20.times { game.move_bom!(10_000) }

      expect(game.stock_market.max_reached?).to be_falsy
      expect(game.class::GAME_END_CHECK).not_to have_key(:stock_market)
      expect(game.stock_market.market.flatten.compact.select(&:end_game_trigger?)).to be_empty
    end

    it 'uses its own card view' do
      expect(game.corporation_view(bom)).to eq('bank_of_money')
      expect(game.corporation_view(game.corporation_by_id('ENR'))).to be_nil
    end
  end

  describe 'operating round' do
    let(:corporation) { game.corporation_by_id('ENR') }
    let(:first_build) { game.hex_by_id('B21') }

    it 'runs track, routes, trains and then redeem in each corporation turn' do
      steps = game.operating_round(1).steps.map(&:class)

      expect(steps).to include(Engine::Game::G1892CT::Step::Track, Engine::Game::G1892CT::Step::RedeemShares)
      expect(steps.index(Engine::Game::G1892CT::Step::RedeemShares)).to eq(steps.index(Engine::Game::G1892CT::Step::BuyTrain) + 1)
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

    describe 'emergency train purchase' do
      let(:president) { corporation.owner }

      def step
        game.round.active_step
      end

      def float_and_reach_buy_train
        pass_all
        advance_to_phase('B')
        game.players.each { |p| game.bank.spend(500, p) }
        start_in_stock_round(corporation)
        until corporation.floated?
          share = corporation.shares_of(corporation).reject(&:president).first
          game.process_action(Engine::Action::BuyShares.new(game.current_entity, shares: share, share_price: share.price))
        end
        pass_turn until step.is_a?(Engine::Game::G1892CT::Step::BuyTrain)
        allow(game).to receive(:must_buy_train?).and_return(true)
        corporation.spend(corporation.cash, game.bank)
        president.spend(president.cash, game.bank)
      end

      def take_emergency_loan
        game.process_action(Engine::Action::Choose.new(corporation, choice: 'loan'))
        raise game.exception if game.exception
      end

      def max_out_loans
        game.take_loans!(president, game.player_loan_limit - president.loans.size)
        president.spend(president.cash, game.bank)
      end

      def give_away_shares
        bundle = Engine::ShareBundle.new(president.shares_of(corporation).reject(&:president))
        game.share_pool.transfer_shares(bundle, game.share_pool)
      end

      before { float_and_reach_buy_train }

      it 'offers the president a loan alongside selling shares' do
        expect(step.actions(corporation)).to eq(%w[sell_shares buy_train choose])
        expect(step.choices).to eq('loan' => 'Take a loan (100 L)')
        expect(step.must_take_player_loan?(corporation)).to be(true)
      end

      it 'takes one loan per choice and lets the corporation buy the train' do
        take_emergency_loan

        expect(president.loans.size).to eq(1)
        expect(president.cash).to eq(100)
        expect(step.actions(corporation)).to eq(%w[sell_shares buy_train])

        train = game.depot.min_depot_train
        game.process_action(Engine::Action::BuyTrain.new(corporation, train: train, price: train.price))
        raise game.exception if game.exception

        expect(corporation.trains.map(&:name)).to eq(['2T'])
        expect(president.cash).to eq(20)
      end

      it 'does not offer a loan to a president at the loan limit' do
        max_out_loans

        expect(step.actions(corporation)).to eq(%w[sell_shares buy_train])
      end

      it 'does not offer a loan once the president can cover the cheapest train' do
        game.bank.spend(game.depot.min_depot_price, president)

        expect(step.actions(corporation)).not_to include('choose')
      end

      it 'rejects bankruptcy while a loan is available' do
        give_away_shares

        expect(game.can_go_bankrupt?(president, corporation)).to be(false)
        game.process_action(Engine::Action::Bankrupt.new(corporation))
        expect(game.exception).to be_a(Engine::GameError)
      end

      it 'allows bankruptcy only without sellable shares or loans, and ends the game' do
        give_away_shares
        max_out_loans

        expect(game.can_go_bankrupt?(president, corporation)).to be(true)
        game.process_action(Engine::Action::Bankrupt.new(corporation))
        raise game.exception if game.exception

        expect(president.bankrupt).to be(true)
        expect(game.finished).to be(true)
      end
    end
  end

  describe 'auctions' do
    let(:enr) { game.corporation_by_id('ENR') }
    let(:atco) { game.company_by_id('ATCo') }

    def step
      game.round.active_step
    end

    def bid(target, price)
      key = target.company? ? :company : :corporation
      game.process_action(Engine::Action::Bid.new(game.current_entity, key => target, :price => price))
    end

    before { pass_all }

    it 'replaces par and private purchases in the stock round with auction placement' do
      entity = game.current_entity
      buyable = game.corporations.select { |c| step.can_buy?(entity, c.shares_of(c).first.to_bundle) }

      expect(step.actions(entity)).to eq(%w[buy_shares bid pass])
      expect(buyable).to eq([game.bom])
    end

    it 'requires initial bids of at least face value, twice the lowest par and 150% of CMV rounded up' do
      expect(game.min_auction_bid(atco)).to eq(50)
      expect(game.min_auction_bid(enr)).to eq(135)

      start_in_stock_round(enr)
      expect(game.min_auction_bid(enr)).to eq(105)
    end

    it 'places an item in a slot with its initial bid, without transferring ownership' do
      player = game.current_entity
      bid(atco, 55)

      expect(game.exception).to be_nil
      expect(game.auction_items.map(&:name)).to eq([atco.name])
      expect(game.auction_items.first.price).to eq(55)
      expect(atco.owner).to eq(game.bank)
      expect(player.cash).to eq(200)
      expect(game.available_cash(player)).to eq(145)
    end

    it 'shows the bid, slot and bidder on auctioned corporations and privates' do
      first = game.current_entity
      bid(enr, 170)
      second = game.current_entity
      bid(atco, 50)

      expect(game.status_str(enr)).to eq("Bid: 170 L #1 (#{first.name})")
      expect(game.company_status_str(atco)).to eq("Bid: 50 L #2 (#{second.name})")
      expect(game.status_str(game.corporation_by_id('DHR'))).to be_nil
    end

    it 'reports committed cash to the player view' do
      player = game.current_entity
      bid(atco, 55)

      expect(step.committed_cash(player, false)).to eq(55)
      expect(step.committed_cash(game.current_entity)).to eq(0)
    end

    it 'rejects an initial bid below the minimum' do
      bid(enr, 130)

      expect(game.exception).to be_a(Engine::GameError)
    end

    it 'rejects an initial bid that is not a multiple of 5' do
      bid(enr, 137)

      expect(game.exception).to be_a(Engine::GameError)
      expect(game.auction_items).to be_empty
    end

    it 'rounds minimum bids up to a multiple of 5' do
      expect(game.round_up_to_bid_multiple(100.5)).to eq(105)
      expect(game.round_up_to_bid_multiple(135)).to eq(135)
    end

    it 'rejects an initial bid above the cash not already committed' do
      game.bank.spend(100, game.players.first)
      bid(enr, 250)
      game.players.size.times { pass_turn }
      bid(atco, 55)

      expect(game.exception).to be_a(Engine::GameError)
    end

    it 'allows one placement per turn' do
      player = game.current_entity
      game.bank.spend(500, player)
      bid(atco, 50)

      expect(game.current_entity).not_to eq(player)
    end

    it 'has four auction slots, leaving only share purchases once they are full' do
      game.players.each { |p| game.bank.spend(500, p) }
      targets = [atco, game.company_by_id('CTCo'), game.company_by_id('PhSN'), enr]
      targets.first(3).each { |target| bid(target, game.min_auction_bid(target)) }

      expect(game.auction_items.size).to eq(3)
      expect(game.auction_slot_free?).to be(true)

      bid(targets.last, game.min_auction_bid(targets.last))

      expect(game.exception).to be_nil
      expect(step.actions(game.current_entity)).to eq(%w[buy_shares pass])

      pass_until_round(Engine::Game::G1892CT::Round::Auction)

      pass_bidding
      expect(game.log.map(&:message).grep(/ wins /).size).to eq(4)
    end

    it 'places an over-60% share of another player' do
      start_in_stock_round(enr)
      seller = enr.owner
      enr.shares_of(enr).reject(&:president).first(5).each do |share|
        game.share_pool.transfer_shares(share.to_bundle, seller)
      end
      buyer = game.players.find { |p| p != seller }
      game.round.goto_entity!(buyer) while game.current_entity != buyer

      expect(step.can_bid_share?(seller, enr)).to be(false)
      bid(enr, 105)

      item = game.auction_items.first
      expect(item.name).to eq("ENR 10% Share from #{seller.name}")
      expect(item.seller).to eq(seller)
    end

    describe 'auction round' do
      it 'sells a private to the winner, paying the bank' do
        player = game.current_entity
        bid(atco, 55)
        pass_until_round(Engine::Game::G1892CT::Round::Loan)

        expect(atco.owner).to eq(player)
        expect(player.cash).to eq(200 - 55)
        expect(game.auction_items).to be_empty
      end

      it 'sells an over-60% share to the winner, paying the seller' do
        start_in_stock_round(enr)
        seller = enr.owner
        enr.shares_of(enr).reject(&:president).first(5).each { |share| game.share_pool.transfer_shares(share.to_bundle, seller) }
        buyer = game.players.find { |p| p != seller }
        game.round.goto_entity!(buyer) while game.current_entity != buyer
        bid(enr, 105)
        seller_cash = seller.cash
        game.close_auctions!

        expect(buyer.percent_of(enr)).to eq(10)
        expect(seller.percent_of(enr)).to eq(60)
        expect(seller.cash).to eq(seller_cash + 105)
        expect(buyer.cash).to eq(95)
      end

      describe 'bidding' do
        let(:player_a) { game.player_by_id('a') }
        let(:player_b) { game.player_by_id('b') }
        let(:player_c) { game.player_by_id('c') }

        def enter_auction_round
          bid(atco, 50)
          pass_until_round(Engine::Game::G1892CT::Round::Auction)
        end

        it 'starts with the priority deal, which the auction round does not change' do
          enter_auction_round

          expect(step).to be_a(Engine::Game::G1892CT::Step::AuctionBid)
          expect(game.current_entity).to eq(player_b)
          expect(game.players.first).to eq(player_b)

          bid(atco, 55)
          pass_bidding

          expect(game.players.first).to eq(player_b)
        end

        it 'overbids an item, releasing the outbid player cash' do
          enter_auction_round
          expect(game.available_cash(player_a)).to eq(150)

          bid(atco, 55)

          expect(game.exception).to be_nil
          expect(game.auction_items.first.high_bidder).to eq(player_b)
          expect(game.available_cash(player_a)).to eq(200)
          expect(game.available_cash(player_b)).to eq(145)
          expect(game.log.map(&:message))
            .to include('b bids 55 L on Alexandria Tramway Company in auction slot 1, outbidding a')
          expect(game.current_entity).to eq(player_c)
        end

        it 'does not let the high bidder bid on the same item' do
          enter_auction_round
          2.times { pass_turn }

          expect(game.current_entity).to eq(player_a)
          expect(step.can_bid_item?(player_a, game.auction_items.first)).to be(false)

          bid(atco, 55)
          expect(game.exception).to be_a(Engine::GameError)
        end

        {
          50 => 'Bid must be at least 55 L',
          57 => 'Bids must be multiples of 5 L',
          205 => 'b cannot commit 205 L',
        }.each do |price, message|
          it "rejects a bid of #{price}" do
            enter_auction_round
            bid(atco, price)

            expect(game.exception).to be_a(Engine::GameError)
            expect(game.exception.message).to include(message)
          end
        end

        it 'resolves only after all players pass consecutively, letting passed players bid again' do
          enter_auction_round
          pass_turn
          bid(atco, 55)
          bid(atco, 60)
          bid(atco, 65)
          2.times { pass_turn }

          expect(game.round).to be_a(Engine::Game::G1892CT::Round::Auction)
          expect(game.auction_items.first.high_bidder).to eq(player_b)

          pass_turn

          expect(game.exception).to be_nil
          expect(atco.owner).to eq(player_b)
          expect(player_b.cash).to eq(200 - 65)
          expect(player_a.cash).to eq(200)
          expect(player_c.cash).to eq(200)
        end

        it 'does not let the seller of an over-60% share bid on it' do
          start_in_stock_round(enr)
          seller = enr.owner
          enr.shares_of(enr).reject(&:president).first(5).each do |share|
            game.share_pool.transfer_shares(share.to_bundle, seller)
          end
          game.round.goto_entity!(game.players.find { |p| p != seller }) while game.current_entity == seller
          bid(enr, 105)
          pass_until_round(Engine::Game::G1892CT::Round::Auction)

          expect(step.can_bid_item?(seller, game.auction_items.first)).to be(false)
        end
      end

      describe 'selling' do
        def give_treasury_shares(corporation, holder, count)
          corporation.shares_of(corporation).reject(&:president).first(count).each do |share|
            game.share_pool.transfer_shares(share.to_bundle, holder)
          end
        end

        def enter_auction_round(turn: 2)
          game.instance_variable_set(:@turn, turn)
          start_in_stock_round(enr, par: 80)
          bid(atco, 50)
          pass_until_round(Engine::Game::G1892CT::Round::Auction)
          give_treasury_shares(enr, game.current_entity, 2)
          game.current_entity
        end

        def sell_one(player, corporation)
          bundle = game.sellable_bundles(player, corporation).find { |b| b.num_shares == 1 }
          game.process_action(Engine::Action::SellShares.new(
            player, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent
          ))
        end

        it 'lets a player sell shares and then bid in the same turn' do
          player = enter_auction_round
          cash = player.cash

          expect(step.actions(player)).to eq(%w[bid sell_shares pass])

          sell_one(player, enr)

          expect(game.exception).to be_nil
          expect(game.share_pool.percent_of(enr)).to eq(10)
          expect(player.cash).to eq(cash + 80)
          expect(enr.share_price.price).to eq(71)
          expect(game.current_entity).to eq(player)

          bid(atco, 55)

          expect(game.exception).to be_nil
          expect(game.current_entity).not_to eq(player)
        end

        it 'does not count a pass after a sale toward resolving the auction' do
          sell_one(enter_auction_round, enr)
          3.times { pass_turn }

          expect(game.round).to be_a(Engine::Game::G1892CT::Round::Auction)
          expect(game.auction_items).not_to be_empty

          pass_turn

          expect(game.auction_items).to be_empty
        end

        it 'does not allow sales in the first game round' do
          player = enter_auction_round(turn: 1)

          expect(step.actions(player)).to eq(%w[bid pass])
        end

        it 'does not allow sales beyond the bank pool limit' do
          player = enter_auction_round
          game.share_pool.transfer_shares(Engine::ShareBundle.new(enr.shares_of(enr).reject(&:president).first(5)),
                                          game.share_pool)

          expect(game.share_pool.percent_of(enr)).to eq(50)
          expect(step.actions(player)).to eq(%w[bid pass])
        end

        it 'does not let the seller of an over-60% share sell the share up for auction' do
          game.instance_variable_set(:@turn, 2)
          start_in_stock_round(enr)
          seller = enr.owner
          give_treasury_shares(enr, seller, 5)
          game.round.goto_entity!(game.players.find { |p| p != seller }) while game.current_entity == seller
          bid(enr, 105)
          pass_until_round(Engine::Game::G1892CT::Round::Auction)
          pass_turn until game.current_entity == seller

          expect(game.sellable_bundles(seller, enr).map(&:percent).max).to eq(40)
        end
      end

      it 'is shown in the title auction round view' do
        bid(enr, 170)
        pass_until_round(Engine::Game::G1892CT::Round::Auction)

        expect(game.round.g1892ct_view).to eq(:auction_round)
      end

      it 'lets the winner of a President share par at no more than half the winning bid' do
        player = game.current_entity
        bid(enr, 170)
        pass_until_round(Engine::Game::G1892CT::Round::Auction)
        pass_bidding

        expect(step).to be_a(Engine::Game::G1892CT::Step::AuctionPar)
        expect(step.current_entity).to eq(player)
        expect(step.get_par_prices(player, enr).map(&:price)).to match_array([80, 67])
      end

      it 'makes the winner the acting player while choosing par and Investor Private size' do
        player = game.current_entity
        bid(enr, 170)
        pass_until_round(Engine::Game::G1892CT::Round::Auction)
        pass_bidding

        expect(game.round.current_entity).to eq(player)
        expect(step.committed_cash(player)).to eq(170)

        par = game.stock_market.par_prices.find { |price| price.price == 80 }
        game.process_action(Engine::Action::Par.new(player, corporation: enr, share_price: par))

        expect(step).to be_a(Engine::Game::G1892CT::Step::InvestorSize)
        expect(game.round.current_entity).to eq(player)
      end

      it 'rejects a par above half the winning bid' do
        bid(enr, 170)
        pass_until_round(Engine::Game::G1892CT::Round::Auction)
        pass_bidding
        too_high = game.stock_market.par_prices.find { |price| price.price == 95 }
        game.process_action(Engine::Action::Par.new(step.current_entity, corporation: enr, share_price: too_high))

        expect(game.exception).to be_a(Engine::GameError)
      end

      def win_and_par(price: 170, par: 80)
        player = game.current_entity
        bid(enr, price)
        pass_until_round(Engine::Game::G1892CT::Round::Auction)
        pass_bidding
        share_price = game.stock_market.par_prices.find { |p| p.price == par }
        game.process_action(Engine::Action::Par.new(player, corporation: enr, share_price: share_price))
        player
      end

      def choose_investor(num_shares)
        game.process_action(Engine::Action::Choose.new(game.current_entity, choice: num_shares.to_s))
      end

      let(:investor) { game.company_by_id('INV-ENR') }

      it 'starts the corporation with the winning bid in its treasury' do
        player = win_and_par

        expect(game.exception).to be_nil
        expect(enr.ipoed).to be(true)
        expect(enr.owner).to eq(player)
        expect(enr.share_price.price).to eq(80)
        expect(enr.cash).to eq(170)
        expect(player.cash).to eq(30)
        expect(player.percent_of(enr)).to eq(20)
      end

      it 'asks the President for the Investor Private size after par' do
        player = win_and_par

        expect(step).to be_a(Engine::Game::G1892CT::Step::InvestorSize)
        expect(step.current_entity).to eq(player)
        expect(step.choices).to eq('0' => 'No Investor', '1' => '1 Share', '2' => '2 Shares', '3' => '3 Shares')
      end

      it 'starts the corporation without an Investor Private in the Black phase' do
        advance_to_phase('F')
        win_and_par

        expect(game.exception).to be_nil
        expect(game.pending_investor_corporation).to be_nil
        expect(step).not_to be_a(Engine::Game::G1892CT::Step::InvestorSize)
        expect(investor.owner).to be_nil
        expect(enr.percent_of(enr)).to eq(80)
        expect(game.log.map(&:message)).to include('WWI: ENR starts without an Investor Private')
      end

      it 'asks for the Investor Private size again in the Grey phase' do
        advance_to_phase('G')
        win_and_par

        expect(step).to be_a(Engine::Game::G1892CT::Step::InvestorSize)
      end

      it 'continues without an Investor Private' do
        win_and_par
        choose_investor(0)

        expect(game.exception).to be_nil
        expect(investor.owner).to be_nil
        expect(enr.cash).to eq(170)
        expect(enr.percent_of(enr)).to eq(80)
        expect(game.round).not_to be_a(Engine::Game::G1892CT::Round::Auction)
      end

      it 'starts the Investor Private in the Bank Pool with treasury shares, paying par per share' do
        win_and_par
        choose_investor(3)

        expect(game.exception).to be_nil
        expect(investor.owner).to eq(game.bank)
        expect(investor.percent_of(enr)).to eq(30)
        expect(investor.value).to eq(240)
        expect(enr.percent_of(enr)).to eq(50)
        expect(enr.cash).to eq(170 + 240)
        expect(game.round).not_to be_a(Engine::Game::G1892CT::Round::Auction)
      end

      it 'does not offer the Investor Private for auction' do
        win_and_par
        choose_investor(2)
        pass_until_round(Engine::Round::Stock)

        expect(step.can_bid_company?(game.current_entity, investor)).to be(false)
      end

      it 'rejects an invalid Investor Private size' do
        win_and_par
        choose_investor(4)

        expect(game.exception).to be_a(Engine::GameError)
      end
    end
  end

  describe 'bank round' do
    let(:bom) { game.bom }

    def player(name)
      game.players.find { |p| p.name == name }
    end

    def choose(choice)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: choice.to_s))
    end

    def take_loans_in_first_loan_round(counts)
      pass_all
      place_company('ATCo')
      pass_until_round(Engine::Game::G1892CT::Round::Loan)
      until game.round.is_a?(Engine::Game::G1892CT::Round::Stock)
        count = counts.delete(game.current_entity.name)
        count ? choose(count) : pass_turn
      end
    end

    def give_bom_share(holder)
      share = bom.shares_of(bom).reject(&:president).first
      game.share_pool.transfer_shares(Engine::ShareBundle.new(share), holder)
    end

    def set_cash(holder, amount)
      holder.spend(holder.cash - amount, game.bank) if holder.cash > amount
      game.bank.spend(amount - holder.cash, holder) if holder.cash < amount
    end

    def bank_round_messages
      messages = game.log.map(&:message)
      start = messages.rindex { |message| message.start_with?('-- Bank Round') }
      messages[start..]
    end

    it 'collects interest in priority order and pays half of it, rounded down to 10, as a dividend' do
      take_loans_in_first_loan_round('b' => 3, 'c' => 1)
      give_bom_share(player('a'))
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      debtors = game.players.reject { |p| p.loans.empty? }.map(&:name)
      owes = bank_round_messages.select { |message| message.include?(' owes ') }
      expect(owes.map { |message| message.split.first }).to eq(debtors)
      expect(bank_round_messages).to include('b owes 21 L interest (3 loans at 5%+2%)',
                                             'b pays 21 L interest to the BoM',
                                             'c owes 5 L interest (1 loan at 5%+0%)',
                                             'c pays 5 L interest to the BoM',
                                             'BoM collected 26 L interest and pays a dividend of 10 L (1 L per share)',
                                             'a receives 1 L',
                                             'BoM returns 25 L to The Bank')
      expect(bom.cash).to eq(0)
      expect(bom.share_price.price).to eq(82)
      expect(game.round.active_step).to be_a(Engine::Game::G1892CT::Step::RepayLoans)
    end

    describe 'WWI' do
      it 'is declared when the Black phase starts and moves the BoM CMV one step left immediately' do
        expect(game.wwi?).to be(false)
        expect(game.bank_of_money_notice).to be_nil
        advance_to_phase('F')

        expect(game.wwi?).to be(true)
        expect(game.bank_of_money_notice).to eq('WWI')
        expect(bom.share_price.price).to eq(82)
        expect(game.log.map(&:message)).to include('-- WWI: the BoM CMV moves one step left, and interest in the next '\
                                                   'Bank Round is charged at Prime one step up --',
                                                   "BoM's share price moves down from 90 L to 82 L")
      end

      def auction_atco_then_pass_until_round(klass)
        pass_all
        place_company('ATCo')
        pass_until_round(Engine::Game::G1892CT::Round::Auction)
        yield
        pass_until_round(klass)
      end

      it 'skips a Loan Round that starts in the Black phase' do
        auction_atco_then_pass_until_round(Engine::Round::Stock) { advance_to_phase('F') }

        messages = game.log.map(&:message)
        auctioned = messages.rindex('Items were auctioned in the Auction Round => Loan Round')
        expect(messages[auctioned + 1]).to eq('WWI: no Loan Round during the Black phase')
        expect(messages.count { |message| message.start_with?('-- Loan Round') }).to eq(1)
      end

      it 'runs the Loan Round again in the Grey phase' do
        auction_atco_then_pass_until_round(Engine::Game::G1892CT::Round::Loan) { advance_to_phase('G') }

        expect(game.log.map(&:message)).not_to include('WWI: no Loan Round during the Black phase')
      end

      it 'opens the black 100 Corp Start space in the Black and Grey phases' do
        wwi_space = game.stock_market.market[3][5]
        expect([wwi_space.price, wwi_space.type]).to eq([100, :par_1])
        expect(game.available_par_prices.map(&:price)).to eq([95, 80, 67])

        advance_to_phase('F')
        expect(game.available_par_prices.map(&:price)).to eq([100, 95, 80, 67])

        advance_to_phase('I')
        expect(game.available_par_prices).to include(wwi_space)
      end

      it 'offers the WWI Corp Start space in auction par only when the bid covers it' do
        corporation = game.corporation_by_id('ENR')
        advance_to_phase('F')

        expect(game.auction_par_prices(corporation, 200).map(&:price)).to eq([100, 95, 80, 67])
        expect(game.auction_par_prices(corporation, 199).map(&:price)).to eq([95, 80, 67])
      end

      it 'colors the par spaces yellow, the WWI Corp Start space black and the multiple buy spaces gray' do
        expect(described_class::STOCKMARKET_COLORS.values_at(:par, :par_1, :multiple_buy)).to eq(%i[yellow black gray])
        expect(described_class::MARKET_TEXT[:par_1]).to eq('WWI Corp Start (Black and Grey phases)')
      end

      it 'does not count certs of corporations in the multiple buy spaces towards the cert limit' do
        share_price = game.stock_market.market.flatten.compact.find { |sp| sp.type == :multiple_buy }
        corporation = game.corporations.first
        corporation.share_price = share_price

        expect(corporation.counts_for_limit).to be(false)
        expect(described_class::MARKET_TEXT[:multiple_buy])
          .to eq('Certs not counted towards cert limit; President can buy 2 shares; move up 2 on sell out')
      end

      it 'is not declared again by later phases' do
        advance_to_phase('F')
        game.end_wwi!
        advance_to_phase('G')

        expect(game.wwi?).to be(false)
        expect(bom.share_price.price).to eq(82)
      end

      it 'charges interest at Prime one step up in the next Bank Round only' do
        take_loans_in_first_loan_round('b' => 3, 'c' => 1)
        advance_to_phase('F')
        expect(game.player_card_rows(player('b'))).to eq(['Loans 3/5', '10%+2%=12%'])
        pass_until_round(Engine::Game::G1892CT::Round::Bank)

        expect(bank_round_messages).to include('WWI: interest is charged at 10% instead of the 5% Prime',
                                               'b owes 36 L interest (3 loans at 10%+2%)',
                                               'c owes 10 L interest (1 loan at 10%+0%)')
        expect(bank_round_messages).not_to include("BoM's share price moves down from 90 L to 82 L")
        expect(game.wwi_status).to eq('WWI: interest is charged at 10% (Prime one step up from 5%).')

        pass_until_round(Engine::Game::G1892CT::Round::Stock)

        expect(game.wwi?).to be(false)
        expect(game.log.map(&:message)).to include('WWI: war is over, interest rate reverted to the 5% Prime')
        expect(game.wwi_status).to be_nil
        expect(game.bank_of_money_notice).to be_nil
        expect(game.player_interest_rate(player('b'))).to eq(7)
      end
    end

    it 'moves the BoM CMV by the interest collected, not the dividend' do
      game.bank.spend(90, bom)
      game.pay_bom_dividend!
      expect(bom.share_price.price).to eq(99)

      game.bank.spend(198, bom)
      game.pay_bom_dividend!
      expect(bom.share_price.price).to eq(115)

      game.bank.spend(57, bom)
      game.pay_bom_dividend!
      expect(bom.share_price.price).to eq(109)

      game.bank.spend(55, bom)
      game.pay_bom_dividend!
      expect(bom.share_price.price).to eq(109)
    end

    it 'moves the BoM CMV down at the left edge and up at the right end of a row' do
      game.pay_bom_dividend!
      expect(bom.share_price.coordinates).to eq([1, 0])
      expect(game.log.last.message).to eq("BoM's share price moves down from 90 L to 82 L")

      game.stock_market.move(bom, [2, 12])
      game.bank.spend(400, bom)
      game.pay_bom_dividend!
      expect(bom.share_price.coordinates).to eq([1, 12])
    end

    it 'lets a player who cannot pay raise money by selling shares or taking a loan' do
      take_loans_in_first_loan_round('b' => 3)
      give_bom_share(player('b'))
      set_cash(player('b'), 5)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      step = game.round.active_step
      expect(step).to be_a(Engine::Game::G1892CT::Step::CollectInterest)
      expect(game.current_entity).to eq(player('b'))
      expect(game.round.actions_for(player('b'))).to include('sell_shares', 'choose')
      expect(bank_round_messages).to include('b must raise 16 L by selling shares or taking loans')

      choose('loan')

      expect(player('b').loans.size).to eq(4)
      expect(player('b').cash).to eq(85)
      expect(bank_round_messages).to include('b takes 1 loan from the BoM and receives 100 L',
                                             'b pays 21 L interest to the BoM')
      expect(game.round.active_step).to be_a(Engine::Game::G1892CT::Step::RepayLoans)
    end

    it 'stops the emergency once a share sale covers the interest' do
      take_loans_in_first_loan_round('b' => 3)
      give_bom_share(player('b'))
      set_cash(player('b'), 5)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      bundle = game.bundles_for_corporation(player('b'), bom).first
      game.process_action(Engine::Action::SellShares.new(player('b'), shares: bundle.shares,
                                                                      share_price: bundle.price_per_share,
                                                                      percent: bundle.percent))

      expect(game.exception).to be_nil
      expect(player('b').loans.size).to eq(3)
      expect(player('b').cash).to eq(74)
      expect(game.round.active_step).to be_a(Engine::Game::G1892CT::Step::RepayLoans)
    end

    it 'leaves a player who cannot raise the interest only the choice to declare bankruptcy' do
      take_loans_in_first_loan_round('b' => 3)
      set_cash(player('b'), 5)
      allow(game).to receive(:can_take_emergency_loan?).and_return(false)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      expect(game.current_entity).to eq(player('b'))
      expect(game.round.active_step.actions(player('b'))).to eq(%w[bankrupt])
      expect(game.can_go_bankrupt?(player('b'), nil)).to be(true)
      expect(player('b').bankrupt).to be_falsy
      expect(game.finished).to be(false)

      game.process_action(Engine::Action::Bankrupt.new(player('b')))

      expect(game.exception).to be_nil
      expect(player('b').bankrupt).to be(true)
      expect(bank_round_messages).to include('b cannot pay 21 L interest, pays 5 L to the BoM and is bankrupt',
                                             'BoM collected 5 L interest and pays a dividend of 0 L (0 L per share)')
      expect(game.finished).to be(true)
      expect(game.game_end_reason).to eq(:bankrupt)
    end

    it 'describes the end of the game after this Bank Round while other debtors still pay' do
      take_loans_in_first_loan_round('b' => 3, 'c' => 3)
      set_cash(player('b'), 5)
      set_cash(player('c'), 5)
      allow(game).to receive(:can_take_emergency_loan?).and_return(false)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)
      expect(game.game_ending_description).to be_nil

      game.process_action(Engine::Action::Bankrupt.new(game.current_entity))

      expect(game.finished).to be(false)
      expect(game.game_ending_description).to eq("Bankruptcy : Game ends after this BR's dividend")

      game.process_action(Engine::Action::Bankrupt.new(game.current_entity))

      expect(game.finished).to be(true)
      expect(game.game_ending_description).to eq('Bankruptcy')
    end

    it 'rejects bankruptcy while a player can still sell shares or take a loan' do
      take_loans_in_first_loan_round('b' => 3)
      set_cash(player('b'), 5)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      expect(game.round.actions_for(player('b'))).not_to include('bankrupt')
      expect(game.can_go_bankrupt?(player('b'), nil)).to be(false)

      game.process_action(Engine::Action::Bankrupt.new(player('b')))

      expect(game.exception).to be_a(Engine::GameError)
      expect(player('b').bankrupt).to be_falsy
    end

    it 'scores players as cash plus certificate values minus 100 per loan' do
      take_loans_in_first_loan_round('b' => 3)
      give_bom_share(player('b'))

      expect(game.player_value(player('b'))).to eq(player('b').cash + 90 - 300)
    end

    it 'lets borrowers repay loans with cash, skipping players without loans, until all pass' do
      take_loans_in_first_loan_round('b' => 3)
      give_bom_share(player('b'))
      set_cash(player('b'), 271)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      step = game.round.active_step
      expect(game.current_entity).to eq(player('b'))
      expect(game.round.actions_for(player('b'))).to include('sell_shares', 'choose', 'pass')
      expect(step.choices.keys).to eq(%w[1 2])

      choose(2)

      expect(player('b').loans.size).to eq(1)
      expect(player('b').cash).to eq(51)
      expect(game.bom_loans_taken).to eq(1)
      expect(bank_round_messages).to include('b repays 2 loans to the BoM for 200 L')
      expect(game.current_entity).to eq(player('b'))

      pass_turn
      expect(game.current_entity).to eq(player('b'))

      pass_turn
      expect(round_name).to eq('Loan')
    end

    it 'ends the repayment turn once a player has repaid every loan' do
      take_loans_in_first_loan_round('b' => 1, 'c' => 1)
      set_cash(player('b'), 105)
      pass_until_round(Engine::Game::G1892CT::Round::Bank)

      expect(game.current_entity).to eq(player('b'))
      choose(1)

      expect(player('b').loans).to be_empty
      expect(game.current_entity).to eq(player('c'))

      pass_turn
      expect(round_name).to eq('Loan')
    end
  end
end
