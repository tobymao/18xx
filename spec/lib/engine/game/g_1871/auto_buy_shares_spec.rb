# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G1871::Step::BuySellParSplitShares do
  let(:game) { Engine::Game::G1871::Game.new(%w[a b c], seed: 1) }
  let(:mainline) { game.mainline }
  let!(:round) do
    start_mainline!
    stock_round = game.stock_round
    game.instance_variable_set(:@round, stock_round)
    stock_round
  end
  let(:step) { round.steps.find { |s| s.is_a?(described_class) } }
  let(:player) { round.current_entity }

  def start_mainline!
    president = game.players.find { |p| p != game.union_bank }
    game.par_corporation(mainline, game.stock_market.par_prices.min_by(&:price))
    game.share_pool.buy_shares(president, game.share_by_id("#{mainline.name}_0"))
  end

  def auto_buy(corporation, until_condition:)
    program = Engine::Action::ProgramBuyShares.new(player, corporation: corporation, until_condition: until_condition)
    step.activate_program_buy_shares(player, program)
  end

  def give_exchange_private!
    company = game.company_by_id('MC')
    company.owner = player
    player.companies << company
  end

  def buy_mainline_share!
    share = game.share_pool.shares_of(mainline).reject(&:president).first
    round.process_action(Engine::Action::BuyShares.new(player, shares: share, percent: share.percent))
  end

  it 'disables the program for a corporation that has not been started' do
    unstarted = game.corporations.find { |c| !c.ipoed && c != game.peir }

    expect(auto_buy(unstarted, until_condition: 'float').map(&:class)).to eq([Engine::Action::ProgramDisable])
  end

  it 'keeps an exchange private owner on turn with pass instead of buy_shares after buying' do
    give_exchange_private!
    buy_mainline_share!

    expect(step.actions(player)).not_to include('buy_shares')
    expect(step.actions(player)).to include('pass')
  end

  it 'passes instead of disabling the program after the player has already bought this turn' do
    give_exchange_private!
    buy_mainline_share!

    expect(auto_buy(mainline, until_condition: 5).map(&:class)).to eq([Engine::Action::Pass])
  end

  it 'disables the program when the purchase this turn met the end condition' do
    give_exchange_private!
    buy_mainline_share!

    shares_owned = player.num_shares_of(mainline, ceil: false)

    expect(auto_buy(mainline, until_condition: shares_owned).first).to be_a(Engine::Action::ProgramDisable)
  end

  it 'keeps forcing legacy programs to buy from the market' do
    program = Engine::Action::ProgramBuyShares.new(player, corporation: mainline, until_condition: 5)
    action = step.activate_program_buy_shares(player, program).first

    expect(program.sources).to be_nil
    expect(program.from_market).to be(true)
    expect(action).to be_a(Engine::Action::BuyShares)
    expect(action.bundle.owner).to eq(game.share_pool)
  end

  describe '1871_game_end_final_phase' do
    it 'buys a new program for A from the market despite reserved IPO shares' do
      data = JSON.parse(File.read('public/fixtures/1871/1871_game_end_final_phase.json'))
      game = Engine::Game.load(data, at_action: 90, strict: true).maybe_raise!
      corporation = game.corporation_by_id('A')
      player = game.current_entity
      until_condition = player.num_shares_of(corporation, ceil: false) + 1
      program = Engine::Action::ProgramBuyShares.new(
        player,
        corporation: corporation,
        until_condition: until_condition,
        sources: [:ipo]
      )

      action = game.round.active_step.activate_program_buy_shares(player, program).first

      expect(corporation.ipo_shares).not_to be_empty
      expect(corporation.ipo_shares.none?(&:buyable)).to be(true)
      expect(program.from_market).to be(true)
      expect(action).to be_a(Engine::Action::BuyShares)
      expect(action.bundle.owner).to eq(game.share_pool)
    end
  end
end
