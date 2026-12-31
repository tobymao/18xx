# frozen_string_literal: true

require 'spec_helper'
require_relative 'spec_helper_1835'

describe Engine::Game::G1835::Game do
  let(:game) { Engine::Game::G1835::Game.new(players) }
  let(:by) { game.corporation_by_id('BY') }
  let(:sx) { game.corporation_by_id('SX') }
  let(:ba) { game.corporation_by_id('BA') }
  let(:wt) { game.corporation_by_id('WT') }
  let(:he) { game.corporation_by_id('HE') }
  let(:pr) { game.corporation_by_id('PR') }
  let(:ms) { game.corporation_by_id('MS') }
  let(:ol) { game.corporation_by_id('OL') }
  let(:player_1) { game.players.find { |player| player.id == 'a' } }
  let(:player_2) { game.players.find { |player| player.id == 'b' } }
  let(:player_3) { game.players.find { |player| player.id == 'c' } }
  let(:player_4) { game.players.find { |player| player.id == 'd' } }
  let(:player_5) { game.players.find { |player| player.id == 'e' } }
  let(:player_6) { game.players.find { |player| player.id == 'f' } }
  let(:player_7) { game.players.find { |player| player.id == 'g' } }

  describe 'after_starter_pack_player_order_3' do
    let(:players) { %w[a b c] }
    let(:game) { Engine::Game::G1835::Game.new(players) }

    it 'should not move the PD if everyone passes' do
      3.times do |index|
        pass(game.players[index])
      end
      expect(game.players.first).to eq(player_1)
    end

    it 'should skip a player without money' do
      buy(player_1, 'NF') # player_1 down to 500
      pass(player_2)
      pass(player_3)
      buy(player_1, '1') # player_1 down to 420
      pass(player_2)
      pass(player_3)
      buy(player_1, 'LD') # player_1 down to 230
      pass(player_2)
      pass(player_3)
      buy(player_1, '2') # player_1 down to 60
      pass(player_2)
      pass(player_3)
      # player_1 is skipped, so the draft round ends
      expect(game.players.first).to eq(player_2)
    end
    it 'should skip two players without money' do
      buy(player_1, 'NF') # player_1 down to 500
      buy(player_2, '1') # player_2 down to 520
      pass(player_3)
      buy(player_1, 'LD') # player_1 down to 310
      buy(player_2, '2') # player_2 down to 350
      pass(player_3)
      buy(player_1, '3') # player_1 down to 230
      buy(player_2, '4') # player_2 down to 190
      pass(player_3)
      buy(player_1, 'BY_D') # player_1 down to 46
      buy(player_2, 'BB') # player_1 down to 60
      buy(player_3, 'HB')
      # player_1 is skipped
      # player_2 is skipped
      buy(player_3, '5')
      # player_1 is skipped
      # player_2 is skipped
      pass(player_3)
      expect(game.players.first).to eq(player_1)
    end
    it 'should set the PD properly after the full sale of the starter packet' do
      buy(player_1, 'NF')
      buy(player_2, '1')
      buy(player_3, 'LD')
      buy(player_1, '2')
      buy(player_2, '3')
      buy(player_3, '4')
      buy(player_1, 'BY_D')
      buy(player_2, 'HB')
      buy(player_3, '5')
      buy(player_1, 'BB')
      buy(player_2, '6')
      buy(player_3, 'PB')
      # player_1 is skipped
      buy(player_2, 'OBB')

      expect(game.players.first).to eq(player_3)
    end

    it 'should not get stuck in later draft rounds even if the PD cannot afford anything' do
      buy(player_1, 'NF')
      buy(player_2, 'LD')
      buy(player_3, '2')
      buy(player_1, '3')
      buy(player_2, '4')
      buy(player_3, 'BY_D')
      buy(player_1, 'BB')
      buy(player_2, '1')
      buy(player_3, 'OBB')
      buy(player_1, 'HB')
      buy(player_2, '5')
      pass(player_3)
      buy(player_1, '6')
      # Pfalzbahnen was not sold, so BY does not float

      # skip laying track and buying trains for all minors
      12.times do
        pass(game.current_entity)
      end

      # no player can afford the Pfalzbahnen, so the draft is skipped entirely

      expect(game.current_entity).to eq(game.minor_by_id('1'))

      # skip laying track and buying trains for all minors
      12.times do
        pass(game.current_entity)
      end

      # player 2 has the PD, but they don't have enough money and are skipped, same as player 3
      expect(game.current_entity).to eq(player_1)
    end
  end

  describe 'after_starter_pack_player_order_4' do
    let(:players) { %w[a b c d] }
    let(:game) { Engine::Game::G1835::Game.new(players) }

    it 'should not move the PD if everyone passes' do
      4.times do |index|
        pass(game.players[index])
      end
      expect(game.players.first).to eq(player_1)
    end

    it 'should set the PD properly after the full sale of the starter packet' do
      buy(player_1, 'NF')
      buy(player_2, 'LD')
      pass(player_3)
      buy(player_4, '1')
      buy(player_1, '2')
      buy(player_2, 'BY_D')
      buy(player_3, '4')
      buy(player_4, '3')
      pass(player_1)
      # player_2 is skipped. Still has 101, but no current option
      buy(player_3, 'BB')
      buy(player_4, 'PB')
      buy(player_1, 'OBB')
      buy(player_2, '5')
      buy(player_3, 'HB')
      pass(player_4)
      buy(player_1, '6')

      expect(game.players.first).to eq(player_2)
    end
  end

  describe 'after_starter_pack_player_order_5' do
    let(:players) { %w[a b c d e] }
    let(:game) { Engine::Game::G1835::Game.new(players) }

    it 'should not move the PD if everyone passes' do
      5.times do |index|
        pass(game.players[index])
      end
      expect(game.players.first).to eq(player_1)
    end

    it 'should set the PD properly after the full sale of the starter packet' do
      buy(player_1, 'NF')
      buy(player_2, '1')
      buy(player_3, 'LD')
      buy(player_4, '2')
      buy(player_5, '3')
      buy(player_1, '4')
      buy(player_2, 'BY_D')
      buy(player_3, 'BB')
      buy(player_4, 'HB')
      buy(player_5, '5')
      buy(player_1, '6')
      buy(player_2, 'OBB')
      # player 3 is skipped
      # player 4 is skipped
      buy(player_5, 'PB')
      expect(game.players.first).to eq(player_1)
    end
  end

  describe 'after_starter_pack_player_order_6' do
    let(:players) { %w[a b c d e f] }
    let(:game) { Engine::Game::G1835::Game.new(players) }

    it 'should not move the PD if everyone passes' do
      6.times do |index|
        pass(game.players[index])
      end
      expect(game.players.first).to eq(player_1)
    end

    it 'should set the PD properly after the full sale of the starter packet' do
      buy(player_1, 'NF')
      buy(player_2, '1')
      buy(player_3, 'LD')
      buy(player_4, '2')
      buy(player_5, '3')
      buy(player_6, '4')
      buy(player_1, 'BY_D')
      buy(player_2, 'BB')
      buy(player_3, 'PB')
      buy(player_4, 'HB')
      buy(player_5, 'OBB')
      buy(player_6, '5')
      # player 1 is skipped
      buy(player_2, '6')
      expect(game.players.first).to eq(player_3)
    end
  end

  describe 'after_starter_pack_player_order_7' do
    let(:players) { %w[a b c d e f g] }
    let(:game) { Engine::Game::G1835::Game.new(players) }

    it 'should not move the PD if everyone passes' do
      7.times do |index|
        pass(game.players[index])
      end
      expect(game.players.first).to eq(player_1)
    end

    it 'should set the PD properly after the full sale of the starter packet' do
      buy(player_1, 'NF')
      buy(player_2, '1')
      buy(player_3, 'LD')
      buy(player_4, '2')
      buy(player_5, '3')
      buy(player_6, '4')
      buy(player_7, 'BY_D')
      buy(player_1, 'BB')
      buy(player_2, 'HB')
      buy(player_3, '5')
      buy(player_4, '6')
      buy(player_5, 'OBB')
      buy(player_6, 'PB')
      expect(game.players.first).to eq(player_7)
    end
  end

  describe 'start_packet_sale' do
    let(:players) { %w[a b c] }

    def may_purchase?(company_id)
      game.active_step.may_purchase?(game.company_by_id(company_id))
    end

    it 'should implement the vanilla start packet draft' do
      %w[NF 1].each do |company_id|
        expect(may_purchase?(company_id)).to be true
      end
      %w[LD 2 3 4 BY_D BB HB 5 6 OBB PB].each do |company_id|
        expect(may_purchase?(company_id)).to be false
      end

      # players buy the second row
      buy(player_1, '1')
      expect(may_purchase?('LD')).to be true

      buy(player_2, 'LD')
      expect(may_purchase?('2')).to be true

      buy(player_3, '2')

      # now the first row has minor 1 and the second row is empty. The third row is still not purchasable
      %w[3 4 BY_D BB HB 5 6 OBB PB].each do |company_id|
        expect(may_purchase?(company_id)).to be false
      end

      buy(player_1, 'NF')

      # now the first and second row are empty, the entire third row becomes available
      %w[3 4 BY_D BB].each do |company_id|
        expect(may_purchase?(company_id)).to be true
      end
      %w[5 6 OBB PB].each do |company_id|
        expect(may_purchase?(company_id)).to be false
      end

      buy(player_2, '3')
      buy(player_3, '4')

      # there are still 2 companies in the third row, so the entire last row is unavailable
      %w[5 6 OBB PB].each do |company_id|
        expect(may_purchase?(company_id)).to be false
      end

      buy(player_1, 'BB')

      # only one company (BY_D) left in the third row, first company of row four must be available
      expect(may_purchase?('HB')).to be true
      %w[6 OBB PB].each do |company_id|
        expect(may_purchase?(company_id)).to be false
      end

      buy(player_2, 'HB')
      buy(player_3, '5')
      pass(player_1)
      buy(player_2, '6')
      pass(player_3)
      buy(player_1, 'OBB')
      # player_2 is out of money
      pass(player_3)
      buy(player_1, 'PB')
      # player_2 is out of money
      buy(player_3, 'BY_D')

      # START PACKET SOLD

      # player 3 bought the BY director share, but player 1 already had 30%, so player 1 must be the director
      expect(by.owner).to eq(player_1)

      expect(game.minor_by_id('1').owner).to eq(player_1)
    end
  end

  def sell_start_packet
    buy(player_1, 'NF')
    buy(player_2, '2')
    buy(player_3, 'LD')
    buy(player_1, '1')
    buy(player_2, '3')
    buy(player_3, '4')
    buy(player_1, 'BY_D')
    buy(player_2, 'BB')
    buy(player_3, 'HB')
    buy(player_1, 'OBB')
    buy(player_2, '5')
    buy(player_3, '6')
    buy(player_1, 'PB')

    expect(player_1.percent_of(by)).to be 50
    expect(player_3.percent_of(game.corporation_by_id('SX'))).to be 20

    # player_2 has priority deal
    expect(game.players.first).to eq(player_2)
    # Final distribution is:
    # player 1: NF, 1, OBB, PR, 50% BY
    # player 2: 2, 3, 5, BB
    # player 3: 4, 6, HB, 20% SX
  end

  describe 'cert_limit' do
    let(:players) { %w[a b c] }

    it 'increases the cert limit when having 80% or more of a corp' do
      expect(game.cert_limit(player_1)).to be 19
      expect(game.cert_limit(player_2)).to be 19
      expect(game.cert_limit(player_3)).to be 19

      player_1.set_cash(3000, game.bank)
      player_2.set_cash(3000, game.bank)
      player_3.set_cash(3000, game.bank)
      sell_start_packet

      pass(player_2)
      pass(player_3)
      3.times do
        buy_shares(player_1, 'BY')
        pass(player_2)
        pass(player_3)
      end

      expect(player_1.percent_of(by)).to be 80
      expect(game.cert_limit(player_1)).to be 20
      expect(game.cert_limit(player_2)).to be 19
      expect(game.cert_limit(player_3)).to be 19

      8.times do
        buy_shares(player_1, 'SX')
        pass(player_2)
        pass(player_3)
      end

      expect(player_1.percent_of(game.corporation_by_id('SX'))).to be 80
      expect(game.cert_limit(player_1)).to be 21
      expect(game.cert_limit(player_2)).to be 19
      expect(game.cert_limit(player_3)).to be 19
    end
  end

  describe 'cert_packages_in_SR' do
    let(:players) { %w[a b c] }
    def purchasable?(corporation)
      game.corporation_available?(corporation) && corporation.ipoed
    end

    it 'makes cert packages available at the proper time' do
      # we test the availability of all cert packages before the first OR by giving everyone a lot of money.
      # By doing this we don't have to bother with 'pass' actions after buying, because as long as a company hasn't operated,
      # its shares cannot be sold, so 'pass' is not an option after buying
      player_1.set_cash(3000, game.bank)
      player_2.set_cash(3000, game.bank)
      player_3.set_cash(3000, game.bank)
      sell_start_packet

      %w[BA WT HE PR OL MS].map { |id| game.corporation_by_id(id) }.each { |corp| expect(purchasable?(corp)).to be false }

      # let player 1 buy BY up to 100%
      5.times do
        pass(player_2)
        pass(player_3)
        buy_shares(player_1, 'BY')
      end
      pass(player_2)

      # let player 3 buy SX up to 100%
      7.times do
        buy_shares(player_3, 'SX')
        pass(player_1)
        pass(player_2)
      end
      buy_shares(player_3, 'SX')
      # first package gone, BA, WT, HE, and PR get IPO'ed, but only BA can be purchased
      %w[BA WT HE PR].map { |id| game.corporation_by_id(id) }.each { |corp| expect(corp.ipoed).to be true }
      expect(game.corporation_available?(ba)).to be true
      %w[WT HE PR].map { |id| game.corporation_by_id(id) }.each { |corp| expect(game.corporation_available?(corp)).to be false }
      %w[OL MS].map { |id| game.corporation_by_id(id) }.each { |corp| expect(purchasable?(corp)).to be false }

      # buying the BA director makes PR available
      buy_shares(player_1, 'BA')
      expect(game.corporation_available?(pr)).to be true
      3.times do
        pass(player_2)
        pass(player_3)
        buy_shares(player_1, 'BA')
      end

      # buying 50% of BA makes WT available
      expect(game.corporation_available?(game.corporation_by_id('WT'))).to be true

      3.times do
        buy_shares(player_2, 'WT')
        pass(player_3)
        buy_shares(player_1, 'BA')
      end
      expect(game.corporation_available?(game.corporation_by_id('HE'))).to be false

      # buying 50% of WT makes HE available
      buy_shares(player_2, 'WT')
      expect(game.corporation_available?(game.corporation_by_id('HE'))).to be true

      6.times do
        buy_shares(player_3, 'HE')
        pass(player_1)
        pass(player_2)
      end

      buy_shares(player_3, 'HE')
      pass(player_1)

      4.times do
        buy_shares(player_2, 'PR')
        pass(player_3)
        pass(player_1)
      end

      2.times do
        buy_shares(player_2, 'WT')
        pass(player_3)
        pass(player_1)
      end
      buy_shares(player_2, 'WT')
      pass(player_3)

      # There are now one BA, one WT, and one HE share left, each has 20%
      %w[BA WT HE].map { |corp_id| game.corporation_by_id(corp_id) }.each { |corp| expect(corp.shares.first.percent).to be 20 }

      pass(player_1)
      buy_shares(player_2, 'WT')
      [player_3, player_1].each { |player| pass(player) }
      buy_shares(player_2, 'BA')

      %w[OL MS].map { |id| game.corporation_by_id(id) }.each { |corp| expect(purchasable?(corp)).to be false }

      # let's buy the last share of the package IPO-ing MS and OL and making MS available
      buy_shares(player_3, 'HE')
      %w[OL MS].map { |id| game.corporation_by_id(id) }.each { |corp| expect(corp.ipoed).to be true }
      expect(game.corporation_available?(game.corporation_by_id('MS'))).to be true
      pass(player_1)

      # let's buy the first three MS shares and check if we got 60%
      3.times do
        buy_shares(player_2, 'MS')
        [player_3, player_1].each { |player| pass(player) }
      end

      expect(player_2.percent_of(game.corporation_by_id('MS'))).to be 60
    end
  end

  describe 'PR_conversion' do
    let(:players) { %w[a b c] }
    def bring_game_to_pr_conversion
      player_1.set_cash(3000, game.bank)
      player_2.set_cash(3000, game.bank)
      player_3.set_cash(3000, game.bank)
      sell_start_packet
      game.players.each do |player|
        pass(player)
      end
      minor_1 = game.minor_by_id('1')
      minor_1.set_cash(3000, game.bank)
      pass(minor_1) # skip track

      # let's remove all trains before the 4T
      %w[2 2+2 3 3+3].each { |train| game.depot.export_all!(train) }

      # and then buy that to trigger the PR conversion
      train = game.depot.depot_trains.first
      game.process_action(Engine::Action::BuyTrain.new(minor_1, train: train, price: train.price))

      expect(game.active_step.current_actions).to include('choose')
    end

    it 'makes minor 2 discard down to the new train limit before deciding on PR' do
      player_1.set_cash(3000, game.bank)
      player_2.set_cash(3000, game.bank)
      player_3.set_cash(3000, game.bank)
      sell_start_packet
      game.players.each do |player|
        pass(player)
      end
      minor_1 = game.minor_by_id('1')
      minor_2 = game.minor_by_id('2')
      minor_1.set_cash(3000, game.bank)
      pass(minor_1) # skip track

      %w[2 2+2].each { |train| game.depot.export_all!(train) }
      game.depot.upcoming.select { |train| train.name == '3' }.take(2).each do |train|
        game.buy_train(minor_2, train, :free)
      end
      %w[3 3+3].each { |train| game.depot.export_all!(train) }

      train = game.depot.depot_trains.first
      game.process_action(Engine::Action::BuyTrain.new(minor_1, train: train, price: train.price))

      expect(game.active_step).to be_a(Engine::Step::DiscardTrain)
      expect(game.current_entity).to eq(minor_2)

      game.process_action(Engine::Action::DiscardTrain.new(minor_2, train: minor_2.trains.last)).maybe_raise!

      expect(game.active_step).to be_a(Engine::Game::G1835::Step::MinorExchange)
      expect(game.current_entity).to eq(minor_2)
      game.process_action(Engine::Action::Choose.new(minor_2, choice: 'form')).maybe_raise!
      expect(game.corporation_by_id('PR').trains.map(&:name)).to eq(['3'])
    end

    def bring_game_to_start_of_or_after_pr_conversion_became_possible
      bring_game_to_pr_conversion

      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      5.times do
        pass(game.current_entity) # pass track
        pass(game.current_entity) # pass train buy
      end
      pass(game.current_entity) # pass track for BY
      pass(game.current_entity) # pass token for BY
      train = game.depot.depot_trains.first
      game.process_action(Engine::Action::BuyTrain.new(game.current_entity, train: train, price: train.price))
      pass(game.current_entity) # pass more trains for BY

      # do not form the Preußen at the beginning of the SR
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline')).maybe_raise!
      3.times do
        pass(game.current_entity) # pass stock round
      end
      expect(game.round).to be_a(Engine::Round::Operating)
      expect(game.round.active_step).to be_a(Engine::Game::G1835::Step::MinorExchange)
    end

    it 'should continue with minor 2 in the OR after 1 triggered the PR conversion and 2 declines' do
      bring_game_to_pr_conversion

      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      expect(game.current_entity).to eq(game.minor_by_id('2'))
      expect(game.active_step.current_actions).not_to include('choose')
      expect(game.round.class.short_name).to eq('OR')
    end

    it 'should let the owner of minor 2 convert all of their preprussians and privates first' do
      bring_game_to_pr_conversion

      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'form'))
      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'fold_in'))
      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'fold_in'))
      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'fold_in'))

      expect(player_2.percent_of(pr)).to be 30
    end

    it 'should transfer the ownership of PR if another player converts more shares' do
      bring_game_to_pr_conversion

      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'form'))
      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))

      expect(game.current_entity).to eq(game.minor_by_id('4'))
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'fold_in'))
      expect(game.current_entity).to eq(game.minor_by_id('6'))
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'fold_in'))

      expect(player_2.percent_of(pr)).to be 10
      expect(player_3.percent_of(pr)).to be 15
      expect(pr.owner).to eq(player_3)
    end

    it 'should pay out PR privates if PR is elected to not float yet' do
      bring_game_to_start_of_or_after_pr_conversion_became_possible
      player_2_cash = player_2.cash
      player_3_cash = player_3.cash

      expect(game.current_entity.owner).to eq(player_2)
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline')).maybe_raise!

      expect(game.current_entity).to eq(game.minor_by_id('1'))
      # player 2 (BB -> 25) and player 3 (HB -> 30, LD -> 20) still have their privates, so they need to pay out
      expect(player_2.cash).to eq(player_2_cash + 25)
      expect(player_3.cash).to eq(player_3_cash + 30 + 20)
    end

    it 'should pay out PR privates if they are not folded in' do
      bring_game_to_start_of_or_after_pr_conversion_became_possible
      player_2_cash = player_2.cash
      player_3_cash = player_3.cash

      # Form Preußen, but don't fold anything in
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'form'))
      7.times do
        game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      end

      expect(game.current_entity).to eq(game.minor_by_id('1'))
      # player 2 (BB -> 25) and player 3 (HB -> 30, LD -> 20) still have their privates, so they need to pay out
      expect(player_2.cash).to eq(player_2_cash + 25)
      expect(player_3.cash).to eq(player_3_cash + 30 + 20)
    end

    it 'should not pay out PR privates that have been folded in' do
      bring_game_to_start_of_or_after_pr_conversion_became_possible
      player_2_cash = player_2.cash
      player_3_cash = player_3.cash

      # Form Preußen, but don't fold anything in
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'form'))

      # do not fold in anything but Player 3's HB
      5.times do
        game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      end
      expect(game.current_entity).to eq(game.company_by_id('HB'))
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'fold_in'))

      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))
      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline'))

      expect(game.current_entity).to eq(game.minor_by_id('1'))
      # player 2 (BB -> 25) and player 3 (LD -> 20) still have their privates, so they need to pay out
      expect(player_2.cash).to eq(player_2_cash + 25)
      expect(player_3.cash).to eq(player_3_cash + 20)
    end

    it 'should not pay out PR privates again when PR is formed automatically after declining' do
      bring_game_to_start_of_or_after_pr_conversion_became_possible
      player_2_cash = player_2.cash
      player_3_cash = player_3.cash

      game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline')).maybe_raise!
      expect(player_2.cash).to eq(player_2_cash + 25)
      expect(player_3.cash).to eq(player_3_cash + 30 + 20)

      player_2_cash = player_2.cash
      player_3_cash = player_3.cash

      minor_2 = game.minor_by_id('2')
      minor_2.set_cash(3000, game.bank)
      pass(game.current_entity) # minor 1 skips track
      pass(game.current_entity) # minor 2 skips track
      train = game.depot.depot_trains.first
      game.process_action(Engine::Action::BuyTrain.new(minor_2, train: train, price: train.price)).maybe_raise!

      by.set_cash(3000, game.bank)
      pass(game.current_entity) until game.current_entity == by && game.round.active_step.actions(by).include?('buy_train')

      train = game.depot.depot_trains.first
      game.process_action(Engine::Action::BuyTrain.new(by, train: train, price: train.price)).maybe_raise!

      while game.round.active_step.is_a?(Engine::Game::G1835::Step::MinorExchange)
        game.process_action(Engine::Action::Choose.new(game.current_entity, choice: 'decline')).maybe_raise!
      end

      expect(player_2.cash).to eq(player_2_cash)
      expect(player_3.cash).to eq(player_3_cash)
      expect(game.prussian.floated?).to be true
      expect(game.round.entities).not_to include(game.prussian)
    end
  end

  describe 'nationalization' do
    let(:players) { %w[a b c] }
    it 'is possible to nationalize' do
      # ignore cash limits for now....
      player_1.set_cash(3000, game.bank)
      player_2.set_cash(3000, game.bank)
      player_3.set_cash(3000, game.bank)
      sell_start_packet

      buy_shares(player_2, 'BY')
      pass(player_3)
      buy_shares(player_1, 'BY')
      # player_1 now has 60% and player_2 has 10% of BY, so player_1 can nationalize
      pass(player_2)
      pass(player_3)

      nationalization_price = 138 # BY stock value is 92
      # give player 1 exactly the money they need for the nationlization
      player_1.set_cash(nationalization_price, game.bank)
      player_1_cash_before = player_1.cash
      player_2_cash_before = player_2.cash
      buy_shares(player_1, 'BY', 10, player_2)
      expect(player_1.percent_of(by)).to be 70
      expect(player_2.percent_of(by)).to be 0
      expect(player_1.cash).to be(player_1_cash_before - nationalization_price)
      expect(player_2.cash).to be(player_2_cash_before + nationalization_price)
    end
  end

  describe 'offer_fold_into_prussian_in_SR_and_have_swap_choice_in_OR' do
    it 'numbers rounds when the start packet is not sold in the first draft' do
      game = fixture_at_action(23)

      expect(game.turn).to eq(3)
      expect(game.round).to be_a(Engine::Round::Stock)
      expect(game.log.map(&:message).grep(/^-- (?:Stock|Operating|Draft) Round/)).to eq(
        [
          '-- Operating Round 1.1 (of 1) --',
          '-- Draft Round 2 --',
          '-- Operating Round 2.1 (of 1) --',
          '-- Draft Round 3 --',
          '-- Stock Round 3 --',
        ]
      )
      expect(game.players.first.history.map(&:round)).to eq(['DR 1', 'OR 1.1', 'DR 2', 'OR 2.1', 'DR 3'])
    end

    it 'marks only the owner of the converting entity as active' do
      game = fixture_at_action(345)
      step = game.round.active_step

      expect(step).to be_a(Engine::Game::G1835::Step::MinorExchange)
      expect(game.active_players).to eq([step.current_entity.player])
    end
  end

  describe 'full_game' do
    it 'lets the president sell shares to contribute to a train' do
      game = fixture_at_action(505, clear_cache: true)
      step = game.round.active_step
      corporation = step.current_entity
      player = corporation.owner
      bundle = game.bundles_for_corporation(player, game.corporation_by_id('BY')).find do |candidate|
        step.can_sell?(player, candidate)
      end

      expect(step).to be_a(Engine::Game::G1835::Step::BuyTrain)
      expect(bundle).not_to be_nil
      expect(step.actions(player)).to include('sell_shares')

      game.process_action(Engine::Action::SellShares.new(player, shares: bundle.shares)).maybe_raise!
    end
  end

  describe 'player_value' do
    let(:players) { %w[a b c] }

    it 'does not count private company values' do
      buy(player_1, 'NF')

      expect(player_1.companies).to include(game.company_by_id('NF'))
      expect(player_1.shares).not_to be_empty
      expect(game.player_value(player_1)).to eq(player_1.cash + player_1.shares.sum(&:price))
    end
  end

  describe 'num_certs' do
    let(:players) { %w[a b c] }
    it 'should count companies as certs' do
      expect(game.num_certs(player_1)).to be 0
      # player 1 has one BY share and the NF private, so two certs
      buy(player_1, 'NF')
      expect(game.num_certs(player_1)).to be 2
    end
    it 'should count minors as certs' do
      expect(game.num_certs(player_1)).to be 0
      buy(player_1, '1')
      expect(game.num_certs(player_1)).to be 1
      buy(player_2, 'NF')
      pass(player_3)
      buy(player_1, '2')
      expect(game.num_certs(player_1)).to be 2
    end
  end

  describe 'offer_fold_into_prussian_in_SR_and_have_swap_choice_in_OR' do
    it 'counts Preußen as sold out while exchange shares remain' do
      game = fixture_at_action(391)
      preussen = game.corporation_by_id('PR')

      expect(preussen.reserved_shares).not_to be_empty
      expect(preussen.player_share_holders.values.sum).to be < 100
      expect(game.sold_out?(preussen)).to be true
    end
  end

  describe 'full_game' do
    it 'asks the Preußen director first after Preußen forms automatically' do
      game = fixture_at_action(483)
      game.process_action(Engine::Action::Choose.new(game.minor_by_id('2'), choice: 'decline'))
      game.event_pr_must_form!

      exchange = game.round.steps.find { |step| step.is_a?(Engine::Game::G1835::Step::MinorExchange) }
      expect(exchange.active_entities.map(&:id)).to eq(%w[3 5 6 BB 1 4 HB])
      expect(exchange.active_entities.first.owner).to eq(game.prussian.owner)
    end

    it 'disables auto-pass when a share is nationalized from the player' do
      game = fixture_at_action(377)
      player_1, player_2, player_3, player_4 = ['Player 1', 'Player 2', 'Player 3', 'Player 4'].map do |name|
        game.players.find { |player| player.name == name }
      end
      sx = game.corporation_by_id('SX')

      game.process_action(Engine::Action::ProgramSharePass.new(player_4))
      game.process_action(Engine::Action::Pass.new(player_1))
      game.process_action(Engine::Action::Pass.new(player_2))
      game.process_action(Engine::Action::BuyShares.new(player_3, shares: [player_4.shares_of(sx).first]))
      game.process_action(Engine::Action::Pass.new(player_3))

      auto_actions = game.round.auto_actions
      expect(game.programmed_actions[player_4].size).to eq(1)

      program_disable = auto_actions.find { |action| action.is_a?(Engine::Action::ProgramDisable) }
      expect(program_disable.reason).to eq('Nationalization')

      game.process_action(program_disable)
      expect(game.programmed_actions[player_4]).to be_empty
    end
  end
end
