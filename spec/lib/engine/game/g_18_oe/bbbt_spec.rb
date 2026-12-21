# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE Barclay, Bevan, Barclay and Tritton (§14.4)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { stock_round!(game) }
  let(:step) { round.active_step }
  let(:ability_step) { round_step(round, Engine::Game::G18OE::Step::BBBTAbility) }
  let(:player) { round.current_entity }
  let(:bbbt) { give_company!(player, game.company_by_id('BBBT')) }
  let(:rival) { game.players[1] }

  before { bbbt }

  def choose!(entity, choice, target = nil)
    act!(round, Engine::Action::Choose.new(entity, choice: choice, target: target))
  end

  describe 're-setting a par value' do
    let!(:regional) { start_regional!(game, 'LNWR', player) }

    it 'is offered as one of the private card choices' do
      expect(step.entity_choices(bbbt)).to include('bbbt_repar' => 'Re-set a par value')
    end

    it 'can still be used from the private card after it is turned face down (§6.1)' do
      game.flip_private!(bbbt)

      expect(step.actions(player)).to include('choose')
      expect(step.entity_choices(bbbt).keys).to match_array(%w[bbbt_repar bbbt_custody])

      choose!(player, 'bbbt_repar', bbbt)
      choose!(player, 'repar_75', regional)

      expect(regional.par_price.price).to eq(75)
      expect(bbbt.closed?).to be(true)
    end

    it 'does not count a face-down BBBT as a way to get under the certificate limit' do
      game.flip_private!(bbbt)
      allow(game).to receive(:cert_limit).and_return(0)

      expect(step.must_reduce_privates?(player)).to be(false)
    end

    it 'asks for a corporation and then a valid par value' do
      choose!(player, 'bbbt_repar', bbbt)

      expect(round.active_step).to be(ability_step)
      expect(ability_step.actions(player)).to eq(%w[choose pass])
      expect(ability_step.choice_name).to eq('Re-set a par value')
      expect(ability_step.choice_available?(regional)).to be(true)
      expect(ability_step.entity_choices(regional)).to include('repar_75' => 'Re-par to £75')
      expect(ability_step.entity_choices(regional)).not_to include('repar_60')
    end

    it 'moves the regional par marker permanently and removes the private' do
      choose!(player, 'bbbt_repar', bbbt)
      choose!(player, 'repar_75', regional)

      expect(regional.par_price.price).to eq(75)
      expect(regional.share_price.price).to eq(75)
      expect(regional.share_price.corporations).to include(regional)
      expect(cell(game, 60, :par).corporations).not_to include(regional)
      expect(regional.treasury_shares.first.price).to eq(75)
      expect(bbbt.closed?).to be(true)
      expect(player.companies).not_to include(bbbt)
    end

    it 'can be cancelled without using the private or the stock action' do
      choose!(player, 'bbbt_repar', bbbt)
      act!(round, Engine::Action::Pass.new(player))

      expect(round.active_step).to be(step)
      expect(bbbt.closed?).to be(false)
      expect(regional.par_price.price).to eq(60)
      expect(step.entity_choices(bbbt)).to include('bbbt_repar')
      expect(step.actions(player)).not_to eq(['choose'])
    end

    it 'converts a re-parred regional at the matching major par value' do
      allow(game).to receive(:major_phase?).and_return(true)
      choose!(player, 'bbbt_repar', bbbt)
      choose!(player, 'repar_90', regional)
      convert!(round, regional)

      expect(regional.type).to eq(:major)
      expect(regional.par_price.price).to eq(120)
      expect(regional.share_price.price).to eq(120)
    end

    it 'rejects a par value of the wrong type' do
      choose!(player, 'bbbt_repar', bbbt)

      expect { choose!(player, 'repar_120', regional) }.to raise_error(Engine::GameError)
    end

    context 'with a major' do
      let!(:major) { start_major!(game, 'LNWR', player) }

      it 'moves the par marker and the market value together' do
        choose!(player, 'bbbt_repar', bbbt)
        choose!(player, 'repar_120', major)

        expect(major.par_price.price).to eq(120)
        expect(major.share_price.price).to eq(120)
        expect(cell(game, 120, :convert_range).corporations).to include(major)
        expect(cell(game, 75, :convert_range).corporations).not_to include(major)
        expect(major.treasury_shares.first.price).to eq(120)
      end

      it 'is no longer offered once the par marker is removed' do
        game.remove_major_par_markers!

        expect(step.entity_choices(bbbt)).not_to include('bbbt_repar')
      end
    end
  end

  describe 'operating round' do
    let!(:regional) { start_regional!(game, 'LNWR', player) }

    it 'offers entity choices for a controlled regional' do
      allow(game).to receive(:major_phase?).and_return(true)
      oround = enter_round!(game, game.operating_round(1))
      oround.instance_variable_set(:@current_operator, regional)
      special = round_step(oround, Engine::Game::G18OE::Step::SpecialChoose)

      expect(special.actions(bbbt)).to eq(['choose_ability'])
      expect(special.choices_ability(bbbt)).to eq('use' => 'Re-set a par value')

      act!(oround, Engine::Action::ChooseAbility.new(bbbt, choice: 'use'))

      ability = round_step(oround, Engine::Game::G18OE::Step::BBBTAbility)
      expect(oround.active_step).to be(ability)
      expect(ability.choice_corporations(regional)).to include(regional)
      expect(ability.entity_choices(regional)).to include('repar_90' => 'Re-par to £90')

      act!(oround, Engine::Action::Choose.new(regional, choice: 'repar_90', target: regional))

      expect(regional.par_price.price).to eq(90)
      expect(bbbt.closed?).to be(true)
    end

    it 'cancels from the entity step without using the private' do
      allow(game).to receive(:major_phase?).and_return(true)
      oround = enter_round!(game, game.operating_round(1))
      oround.instance_variable_set(:@current_operator, regional)
      special = round_step(oround, Engine::Game::G18OE::Step::SpecialChoose)
      act!(oround, Engine::Action::ChooseAbility.new(bbbt, choice: 'use'))

      act!(oround, Engine::Action::Pass.new(regional))

      expect(oround.active_step).not_to be_a(Engine::Game::G18OE::Step::BBBTAbility)
      expect(regional.par_price.price).to eq(60)
      expect(bbbt.closed?).to be(false)
      expect(game.bbbt_available?).to be(true)
      expect(special.actions(bbbt)).to eq(['choose_ability'])
    end

    it 'is not offered in another player\'s operating round' do
      allow(game).to receive(:major_phase?).and_return(true)
      oround = enter_round!(game, game.operating_round(1))
      oround.instance_variable_set(:@current_operator, regional)
      player.companies.delete(bbbt)
      bbbt.owner = rival
      rival.companies << bbbt
      special = round_step(oround, Engine::Game::G18OE::Step::SpecialChoose)

      expect(special.actions(bbbt)).to eq([])
    end
  end

  describe 'custodianship' do
    let!(:regional) { start_regional!(game, 'LNWR', player) }
    let(:reserved) { game.custodial_share(regional) }

    def reserve!(corporation = regional)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', corporation)
    end

    it 'reserves the last non-president treasury share and turns the private face down' do
      reserve!

      expect(reserved).to eq(regional.treasury_shares.last)
      expect(bbbt.owner).to eq(player)
      expect(game.face_down_private?(bbbt)).to be(true)
      expect(player.companies).to include(bbbt)
      expect(game.status_array(regional)).to include(['Custodianship: a'])
    end

    it 'blocks other players from buying the reserved share but not the other one' do
      allow(game).to receive(:major_phase?).and_return(true)
      reserve!
      free = regional.treasury_shares.find { |share| share != reserved }
      fund!(game, rival)
      fund!(game, player)

      expect(step.can_buy?(rival, Engine::ShareBundle.new([reserved]))).to be_falsey
      expect(step.can_buy?(rival, Engine::ShareBundle.new([free]))).to be(true)
      expect(step.can_buy?(player, Engine::ShareBundle.new([reserved]))).to be_falsey
    end

    it 'moves the share to the reserved shares and replaces the ability with a description' do
      reserve!

      expect(regional.reserved_shares).to eq([reserved])
      expect(bbbt.all_abilities).to eq([])
      expect(bbbt.desc).to include("one of LNWR's treasury shares")
      expect(game.company_status_str(bbbt)).to eq('Face down')
    end

    it 'lets the owner buy the reserved share once it is the last non-president treasury share' do
      allow(game).to receive(:major_phase?).and_return(true)
      reserve!
      share = reserved
      free = regional.treasury_shares.find { |s| s != share }
      fund!(game, player)

      expect(step.can_buy?(player, share.to_bundle)).to be(false)

      game.share_pool.transfer_shares(Engine::ShareBundle.new(free), game.share_pool)
      price = share.to_bundle.price
      cash = player.cash

      expect(step.can_buy?(player, share.to_bundle)).to be(true)

      act!(round, Engine::Action::BuyShares.new(player, shares: [share]))

      expect(share.owner).to eq(player)
      expect(player.cash).to eq(cash - price)
      expect(game.custodial_share(regional)).to be_nil
      expect(share.buyable).to be(true)
      expect(bbbt).to be_closed
    end

    it 'never lets a rival buy the reserved share' do
      allow(game).to receive(:major_phase?).and_return(true)
      reserve!
      game.share_pool.transfer_shares(Engine::ShareBundle.new(regional.treasury_shares.find { |s| s != reserved }),
                                      game.share_pool)
      fund!(game, rival)

      expect(step.can_buy?(rival, reserved.to_bundle)).to be_falsey
    end

    it 'makes the share buyable again when the reservation ends without a purchase' do
      reserve!
      share = reserved
      game.share_pool.transfer_shares(share.to_bundle, game.share_pool)

      expect(game.custodial_share(regional)).to be_nil
      expect(share.buyable).to be(true)
    end

    it 'only lets the owner buy the reserved share, and ends the reservation when bought' do
      allow(game).to receive(:major_phase?).and_return(true)
      reserve!
      free = regional.treasury_shares.find { |share| share != reserved }
      fund!(game, player)

      game.share_pool.buy_shares(player, free)
      expect(game.custodial_share(regional)).to eq(reserved)

      game.share_pool.buy_shares(player, reserved)
      expect(game.custodial_share(regional)).to be_nil
      expect(bbbt).to be_closed
    end

    it 'keeps the reservation at the ownership cap' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'PLM', player)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', major)
      reservation = game.custodial_share(major)
      take_treasury_shares!(game, player, major, 4)

      expect(player.percent_of(major)).to eq(60)
      expect(step.can_buy?(player, reservation.to_bundle)).to be(false)
      expect(game.custodial_share(major)).to eq(reservation)
    end

    it 'cannot reserve a regional once one secondary share is sold' do
      allow(game).to receive(:major_phase?).and_return(true)
      fund!(game, rival)
      game.share_pool.buy_shares(rival, regional.treasury_shares.first)

      expect(game.custodial_share_for(regional)).to be_nil
      expect(step.entity_choices(bbbt)).not_to include('bbbt_custody')
    end

    it 'prompts the owner when a rival buys the share, and cancels the purchase' do
      allow(game).to receive(:major_phase?).and_return(true)
      fund!(game, rival)
      bundle = Engine::ShareBundle.new(regional.treasury_shares)
      pass_until!(round, rival)

      act!(round, Engine::Action::BuyShares.new(rival, shares: bundle.shares, percent: 50))

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTResponse)
      expect(round.active_step.choice_name).to eq("Reserve a share of LNWR? #{rival.name} is buying one")
      expect(round.active_step.choices).to eq('reserve' => 'Reserve share')

      act!(round, Engine::Action::Choose.new(player, choice: 'reserve'))

      expect(round.current_entity).to eq(rival)
      expect(rival.percent_of(regional)).to eq(0)
      expect(game.custodial_share(regional)).to eq(regional.treasury_shares.last)
    end

    it 'lets the declined purchase through' do
      allow(game).to receive(:major_phase?).and_return(true)
      fund!(game, rival)
      bundle = Engine::ShareBundle.new(regional.treasury_shares)
      pass_until!(round, rival)
      act!(round, Engine::Action::BuyShares.new(rival, shares: bundle.shares, percent: 50))

      act!(round, Engine::Action::Pass.new(player))

      expect(rival.percent_of(regional)).to eq(50)
      expect(game.custodial_share(regional)).to be_nil
      expect(bbbt.closed?).to be(false)
    end

    it 'only prompts for a major when the purchase would take its last treasury share' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'PLM', player)
      fund!(game, rival)
      pass_until!(round, rival)

      act!(round, Engine::Action::BuyShares.new(rival, shares: [major.treasury_shares.first]))

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BuySellParShares)
      expect(rival.percent_of(major)).to eq(10)
      expect(game.custodial_share(major)).to be_nil

      remaining = major.treasury_shares.reject(&:president)
      remaining[0...-1].each do |share|
        game.share_pool.transfer_shares(Engine::ShareBundle.new(share), game.share_pool)
      end
      buyer = fund!(game, round.current_entity)

      act!(round, Engine::Action::BuyShares.new(buyer, shares: [major.treasury_shares.last]))

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTResponse)
      act!(round, Engine::Action::Choose.new(player, choice: 'reserve'))

      expect(buyer.percent_of(major)).to eq(0)
      expect(game.custodial_share(major)).to eq(major.treasury_shares.last)
    end

    it 'lets a rival buy a different share after the owner reserves the other' do
      allow(game).to receive(:major_phase?).and_return(true)
      fund!(game, rival)
      free = regional.treasury_shares.first
      pass_until!(round, rival)
      act!(round, Engine::Action::BuyShares.new(rival, shares: [free]))

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTResponse)

      act!(round, Engine::Action::Choose.new(player, choice: 'reserve'))

      expect(rival.percent_of(regional)).to eq(25)
      expect(game.custodial_share(regional)).to eq(regional.treasury_shares.last)
    end

    it 'merges using a non-custodial share first, and the custodial share only for the owner' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'LNWR', player)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', major)
      reservation = game.custodial_share(major)
      (major.treasury_shares - [reservation]).each do |share|
        game.share_pool.transfer_shares(Engine::ShareBundle.new(share), player)
      end

      expect(game.merge_share(major, rival)).to be_nil
      expect(game.merge_share(major, player)).to eq(reservation)
    end

    it 'does not let the corporation issue the custodial share (§11.7, §14.4)' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'PLM', player)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', major)
      reservation = game.custodial_share(major)
      others = major.treasury_shares.reject { |share| share == reservation || share.president }
      game.share_pool.transfer_shares(Engine::ShareBundle.new(others), major.owner)
      game.share_pool.transfer_shares(Engine::ShareBundle.new(others.first(2)), game.share_pool)
      fund!(game, major)
      game.share_pool.buy_shares(major, Engine::ShareBundle.new(others.first(2)))

      oround = enter_round!(game, game.operating_round(1))
      oround.instance_variable_set(:@current_operator, major)
      game.remove_major_par_markers!
      issue_step = round_step(oround, Engine::Game::G18OE::Step::IssueShares)
      issue_step.setup

      bundles = issue_step.issuable_shares(major)
      expect(bundles.map { |bundle| bundle.shares.map(&:id) }).to eq([['PLM_1'], %w[PLM_1 PLM_2]])
      expect(bundles.flat_map(&:shares)).not_to include(reservation)

      state = [major.cash, reservation.owner, reservation.buyable, game.custodial_share(major)]
      expect { issue_step.process_sell_shares(Engine::Action::SellShares.new(major, shares: [reservation])) }
        .to raise_error(Engine::GameError)
      expect([major.cash, reservation.owner, reservation.buyable, game.custodial_share(major)]).to eq(state)

      cash = major.cash
      price = bundles.first.price
      issue_step.process_sell_shares(Engine::Action::SellShares.new(major, shares: bundles.first.shares))
      expect(major.cash).to eq(cash + price)
      expect(reservation.owner).to eq(major)
      expect(reservation.buyable).to be(false)
      expect(game.custodial_share(major)).to eq(reservation)
      expect(bbbt).not_to be_closed
      expect(game.face_down_private?(bbbt)).to be(true)
    end

    it 'moves the custodial share to the Open Market and removes the marker when forming a national (§9.4)' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'PLM', player)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', major)
      reservation = game.custodial_share(major)

      game.form_national!(major)
      game.action_processed(nil)

      expect(major.treasury_shares).to be_empty
      expect(reservation.owner).to eq(game.share_pool)
      expect(reservation.buyable).to be(true)
      expect(game.custodial_share(major)).to be_nil
      expect(bbbt).to be_closed
    end

    it 'full-loads a game that issued unreserved treasury shares while a custodial share was held' do
      actions = JSON.parse(File.read(File.join(__dir__, 'bbbt_custodial_issue_actions.json')))
      data = {
        'title' => '18OE France-Prussia Scenario',
        'players' => [{ 'id' => 1, 'name' => 'Player 1' }, { 'id' => 2, 'name' => 'Player 2' }],
        'settings' => { 'seed' => 1305, 'optional_rules' => %w[concessions long_endgame] },
        'actions' => actions,
      }

      loaded = Engine::Game.load(data)

      expect(loaded.exception).to be_nil
      expect(loaded.raw_actions.size).to eq(actions.size)
    end

    it 'full-loads a pre-fix game that issued the custodial share' do
      actions = JSON.parse(File.read(File.join(__dir__, 'bbbt_custodial_issue_actions.json')))
      actions.last.merge!('shares' => %w[POB_1 POB_2], 'percent' => 20)
      data = {
        'title' => '18OE France-Prussia Scenario',
        'players' => [{ 'id' => 1, 'name' => 'Player 1' }, { 'id' => 2, 'name' => 'Player 2' }],
        'settings' => { 'seed' => 1305, 'optional_rules' => %w[concessions long_endgame] },
        'actions' => actions,
      }

      loaded = Engine::Game.load(data)

      expect(loaded.exception).to be_nil
      expect(loaded.raw_actions.size).to eq(actions.size)
    end

    it 'still replays a saved issue that included the custodial share' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'PLM', player)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', major)
      reservation = game.custodial_share(major)
      others = major.treasury_shares.reject { |share| share == reservation || share.president }
      game.share_pool.transfer_shares(Engine::ShareBundle.new(others), major.owner)
      game.share_pool.transfer_shares(Engine::ShareBundle.new(others.first(2)), game.share_pool)
      fund!(game, major)
      game.share_pool.buy_shares(major, Engine::ShareBundle.new(others.first(2)))

      oround = enter_round!(game, game.operating_round(1))
      oround.instance_variable_set(:@current_operator, major)
      game.remove_major_par_markers!
      issue_step = round_step(oround, Engine::Game::G18OE::Step::IssueShares)
      issue_step.setup
      game.instance_variable_set(:@loading, true)

      expect(issue_step.issuable_shares(major).flat_map(&:shares)).not_to include(reservation)
      issue_step.process_sell_shares(Engine::Action::SellShares.new(major, shares: [reservation]))

      expect(reservation.owner).to eq(game.share_pool)
      expect(game.custodial_share(major)).to be_nil
    ensure
      game.instance_variable_set(:@loading, false)
    end

    it 'rejects malformed or non-custodial saved issue bundles while loading' do
      allow(game).to receive(:major_phase?).and_return(true)
      major = start_major!(game, 'PLM', player)
      choose!(player, 'bbbt_custody', bbbt)
      choose!(player, 'custody', major)
      reservation = game.custodial_share(major)
      others = major.treasury_shares.reject { |share| share == reservation || share.president }
      game.share_pool.transfer_shares(Engine::ShareBundle.new(others), major.owner)
      game.share_pool.transfer_shares(Engine::ShareBundle.new(others.first(2)), game.share_pool)
      fund!(game, major)
      game.share_pool.buy_shares(major, Engine::ShareBundle.new(others.first(2)))

      oround = enter_round!(game, game.operating_round(1))
      oround.instance_variable_set(:@current_operator, major)
      game.remove_major_par_markers!
      issue_step = round_step(oround, Engine::Game::G18OE::Step::IssueShares)
      issue_step.setup
      game.instance_variable_set(:@loading, true)

      unreserved = major.treasury_shares.reject { |share| share == reservation }
      state = [major.cash, reservation.owner, game.custodial_share(major)]
      expect do
        issue_step.process_sell_shares(Engine::Action::SellShares.new(major, shares: [reservation], percent: 20))
      end.to raise_error(Engine::GameError)
      expect do
        issue_step.process_sell_shares(Engine::Action::SellShares.new(major, shares: [unreserved.last]))
      end.to raise_error(Engine::GameError)
      expect([major.cash, reservation.owner, game.custodial_share(major)]).to eq(state)
    ensure
      game.instance_variable_set(:@loading, false)
    end
  end

  describe 'share value protection' do
    let!(:major) { start_major!(game, 'LNWR', player) }

    def protect!
      choose!(player, 'bbbt_protect', bbbt)
      choose!(player, 'protect', major)
    end

    it 'protects the share value, turns the private face down, and removes it when the SR ends' do
      protect!

      expect(game.protected_share_value?(major)).to be(true)
      expect(game.face_down_private?(bbbt)).to be(true)
      expect(game.company_status_str(bbbt)).to eq('Face down; Marker: LNWR share value')
      expect(player.companies).to include(bbbt)

      game.next_round!

      expect(game.protected_share_value?(major)).to be(false)
      expect(bbbt).to be_closed
      expect(player.companies).not_to include(bbbt)
    end

    it 'stops every DOWN move for the rest of the SR' do
      allow(game).to receive(:major_phase?).and_return(true)
      protect!
      take_treasury_shares!(game, rival, major, 2)
      pass_until!(round, rival)
      price = major.share_price.price

      2.times do
        share = rival.shares_of(major).reject(&:president).first
        act!(round, Engine::Action::SellShares.new(rival, shares: [share], percent: share.percent))
      end

      expect(major.share_price.price).to eq(price)
    end

    it 'prompts the owner before a president\'s sale and prevents that sale\'s drop' do
      allow(game).to receive(:major_phase?).and_return(true)
      president_major = start_major!(game, 'PLM', rival)
      take_treasury_shares!(game, rival, president_major, 2)
      pass_until!(round, rival)
      share = rival.shares_of(president_major).reject(&:president).first
      price = president_major.share_price.price

      act!(round, Engine::Action::SellShares.new(rival, shares: [share], percent: share.percent))

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTResponse)
      expect(round.active_step.choice_name).to eq(
        "Protect #{president_major.name}'s share value? #{rival.name} is selling a share"
      )

      act!(round, Engine::Action::Choose.new(player, choice: 'protect'))

      expect(president_major.share_price.price).to eq(price)
      expect(game.protected_share_value?(president_major)).to be(true)
    end

    it 'prompts the owner before a non-president sells and prevents the drop' do
      allow(game).to receive(:major_phase?).and_return(true)
      take_treasury_shares!(game, rival, major, 2)
      pass_until!(round, rival)
      share = rival.shares_of(major).reject(&:president).first
      price = major.share_price.price

      act!(round, Engine::Action::SellShares.new(rival, shares: [share], percent: share.percent))

      expect(round.active_step).to be_a(Engine::Game::G18OE::Step::BBBTResponse)
      expect(round.active_step.choice_name).to eq(
        "Protect #{major.name}'s share value? #{rival.name} is selling a share"
      )

      act!(round, Engine::Action::Choose.new(player, choice: 'protect'))

      expect(major.share_price.price).to eq(price)
      expect(game.protected_share_value?(major)).to be(true)
    end

    it 'lets the declined non-president sale move the price' do
      allow(game).to receive(:major_phase?).and_return(true)
      take_treasury_shares!(game, rival, major, 2)
      pass_until!(round, rival)
      share = rival.shares_of(major).reject(&:president).first
      price = major.share_price.price
      act!(round, Engine::Action::SellShares.new(rival, shares: [share], percent: share.percent))

      act!(round, Engine::Action::Pass.new(player))

      expect(major.share_price.price).to be < price
      expect(game.protected_share_value?(major)).to be(false)
    end

    it 'lets the declined presidential sale move the price' do
      allow(game).to receive(:major_phase?).and_return(true)
      president_major = start_major!(game, 'PLM', rival)
      take_treasury_shares!(game, rival, president_major, 2)
      pass_until!(round, rival)
      share = rival.shares_of(president_major).reject(&:president).first
      price = president_major.share_price.price
      act!(round, Engine::Action::SellShares.new(rival, shares: [share], percent: share.percent))

      act!(round, Engine::Action::Pass.new(player))

      expect(president_major.share_price.price).to be < price
      expect(game.protected_share_value?(president_major)).to be(false)
    end

    it 'does not offer regionals as targets' do
      regional = start_regional!(game, 'PLM', player)

      expect(game.protectable?(regional)).to be(false)
      expect(game.protected_corporations).not_to include(regional)
    end

    it 'is offered only once' do
      protect!

      expect(step.entity_choices(bbbt)).not_to include('bbbt_protect')
      expect(step.entity_choices(bbbt)).not_to include('bbbt_repar')
    end
  end

  describe 'private action timing' do
    let!(:regional) { start_regional!(game, 'LNWR', player) }

    it 'is not offered after the player has used a private action' do
      other = give_company!(player, game.company_by_id('SHTC'))
      choose!(player, 'flip_private', other)

      expect(step.entity_choices(bbbt)).to eq({})
    end
  end

  describe 'UK–France' do
    let(:game) { new_game(%w[a b c], klass: Engine::Game::G18OEUKFR::Game) }
    let(:bbbt) { nil }

    it 'has no BBBT and loads a stock round' do
      expect(game.company_by_id('BBBT')).to be_nil
      expect { stock_round!(game) }.not_to raise_error
    end
  end
end
