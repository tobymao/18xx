# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE floating a major (§9.3)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { stock_round!(game) }
  let(:step) { round.active_step }
  let(:president) { round.current_entity }
  let(:others) { game.players.reject { |p| p == president } }
  let(:regional) { start_regional!(game, 'LNWR', president) }

  before { allow(game).to receive(:major_phase?).and_return(true) }

  it "offers conversion to the regional's president" do
    expect(step.actions(regional)).to eq(%w[convert pass])
  end

  it 'offers conversion to a player holding both 25% shares' do
    take_treasury_shares!(game, others.first, regional, 2)

    expect(step.can_convert?(regional, others.first)).to be(true)
  end

  it 'moves the par marker to the matching major par value (§2.2.5)' do
    majors = [60, 65, 70, 75, 80, 90].to_h do |par|
      target = game.stock_market.find_relative_share_price(cell(game, par, :par), regional, %i[right right up])
      [par, [target.price, target.type]]
    end

    expect(majors).to eq(60 => [75, :convert_range], 65 => [80, :convert_range], 70 => [90, :convert_range],
                         75 => [100, :convert_range], 80 => [110, :convert_range], 90 => [120, :convert_range])
  end

  it 'becomes a ten share major with the president holding 20% plus the share bought' do
    convert!(round, regional)

    expect(game.shares_for_corporation(regional).map(&:percent).sort).to eq(([10] * 8) + [20])
    expect(regional.ipo_shares.size).to eq(7)
    expect(president.percent_of(regional)).to eq(30)
  end

  it 'gains six more station tokens' do
    convert!(round, regional)

    expect(regional.tokens.size).to eq(8)
  end

  it 'operates as a major by share value' do
    convert!(round, regional)

    expect(regional.type).to eq(:major)
    expect(game.minor_regional_order).not_to include(regional)
    expect(game.operating_order).to include(regional)
  end

  it 'expands the regional as soon as Convert is clicked' do
    act!(round, Engine::Action::Convert.new(regional))

    expect(regional.type).to eq(:major)
    expect(step.actions(president)).to eq(%w[buy_shares pass])
  end

  it 'does not let the converting player sell the new major' do
    act!(round, Engine::Action::Convert.new(regional))

    expect(step.can_sell?(president, president.shares_of(regional).first.to_bundle)).to be(false)
  end

  context 'with another major holding a sellable share' do
    let(:other) { start_major!(game, 'GWR', president) }
    let(:share) { president.shares_of(other).reject(&:president).first }

    before do
      take_treasury_shares!(game, president, other, 1)
      share
    end

    it 'ends the stock action with the step 5 share purchase' do
      act!(round, Engine::Action::Convert.new(regional))
      act!(round, Engine::Action::BuyShares.new(president, shares: regional.ipo_shares.first, percent: 10))

      expect(round.current_entity).not_to eq(president)
      expect { act!(round, Engine::Action::SellShares.new(president, shares: [share], percent: share.percent)) }
        .to raise_error(Engine::GameError)
    end

    it 'allows selling other shares before the conversion share purchase' do
      act!(round, Engine::Action::Convert.new(regional))

      expect(step.actions(president)).to include('sell_shares', 'buy_shares')
      act!(round, Engine::Action::SellShares.new(president, shares: [share], percent: share.percent))

      expect(president.shares_of(other)).not_to include(share)
      expect(step.actions(president)).to include('buy_shares')
      act!(round, Engine::Action::BuyShares.new(president, shares: regional.ipo_shares.first, percent: 10))

      expect(president.percent_of(regional)).to eq(30)
      expect(round.current_entity).not_to eq(president)
    end

    context 'after a step 1 purchase' do
      before do
        act!(round, Engine::Action::BuyShares.new(president, shares: regional.ipo_shares.first, percent: 25))
        act!(round, Engine::Action::Convert.new(regional))
      end

      it 'keeps the turn open to sell and ends it once nothing is left to sell' do
        expect(step.actions(president)).to eq(%w[sell_shares pass])
        act!(round, Engine::Action::SellShares.new(president, shares: [share], percent: share.percent))

        expect(president.shares_of(other)).not_to include(share)
        expect(round.current_entity).not_to eq(president)
      end

      it 'does not let the president sell the new major' do
        new_share = president.shares_of(regional).reject(&:president).first

        expect(step.actions(president)).to eq(%w[sell_shares pass])
        expect { act!(round, Engine::Action::SellShares.new(president, shares: [new_share], percent: 10)) }
          .to raise_error(Engine::GameError)
      end

      it 'offers no second purchase' do
        expect(step.actions(president)).to eq(%w[sell_shares pass])
        expect { act!(round, Engine::Action::BuyShares.new(president, shares: regional.ipo_shares.first, percent: 10)) }
          .to raise_error(Engine::GameError)
      end
    end
  end

  it "ends the player's turn after the conversion" do
    convert!(round, regional)

    expect(round.current_entity).not_to eq(president)
  end

  it 'gives the converting player another turn before the round can end (§10)' do
    convert!(round, regional)
    pass_until!(round, president)

    expect(step.actions(president)).to include('pass')
  end

  it 'makes a non-president converter buy a share and take the presidency' do
    target = start_regional!(game, 'GWR', others.first)
    take_treasury_shares!(game, president, target, 2)
    act!(round, Engine::Action::Convert.new(target))

    expect(step.actions(president)).not_to include('pass')

    act!(round, Engine::Action::BuyShares.new(president, shares: target.ipo_shares.first, percent: 10))

    expect(target.president?(president)).to be(true)
  end

  it 'does not offer conversion to a non-president who cannot pay for the major share' do
    target = start_regional!(game, 'GWR', others.first)
    take_treasury_shares!(game, president, target, 2)
    president.spend(president.cash, game.bank)

    expect(step.can_convert?(target, president)).to be(false)
    expect(step.actions(target)).to eq([])
  end

  it 'does not offer conversion to a non-president at the certificate limit' do
    target = start_regional!(game, 'GWR', others.first)
    take_treasury_shares!(game, president, target, 2)
    allow(game).to receive(:cert_limit).and_return(game.num_certs(president))

    expect(step.can_convert?(target, president)).to be(false)
    expect(step.actions(target)).to eq([])
  end

  it 'lets a non-president converter sell shares to pay for the major share' do
    major = start_major!(game, 'PLM', president)
    take_treasury_shares!(game, president, major, 1)
    target = start_regional!(game, 'GWR', others.first)
    take_treasury_shares!(game, president, target, 2)
    president.spend(president.cash, game.bank)
    allow(game).to receive(:cert_limit).and_return(game.num_certs(president))

    expect(step.can_convert?(target, president)).to be(true)

    act!(round, Engine::Action::Convert.new(target))
    share = president.shares_of(major).reject(&:president).first
    act!(round, Engine::Action::SellShares.new(president, shares: [share], percent: 10))
    act!(round, Engine::Action::BuyShares.new(president, shares: target.ipo_shares.first, percent: 10))

    expect(target.president?(president)).to be(true)
  end

  context 'with a non-president holding both 25% shares of an unaffordable regional' do
    let(:game) { new_game(%w[a b]) }
    let(:rival) { others.first }
    let(:target) { start_regional!(game, 'LNWR', president) }
    let(:own) { start_regional!(game, 'GWR', rival) }

    before do
      allow(game).to receive(:removable_regional?).and_return(false)
      take_treasury_shares!(game, rival, target, 2)
      own
      rival.spend(rival.cash, game.bank)
    end

    it 'starts the turn without recursing and offers only eligible actions' do
      expect(step.can_convert?(target, rival)).to be(false)
      expect(step.can_convert?(own, rival)).to be(true)

      act!(round, Engine::Action::Pass.new(president))

      expect(round.current_entity).to eq(rival)
      expect(step.actions(rival)).to eq(['pass'])
      expect(step.actions(target)).to eq([])
      expect(step.actions(own)).to eq(%w[convert pass])
    end
  end

  it 'sells treasury shares at par until the stock round ends (§10.2, §10.7)' do
    convert!(round, regional)
    pass_until!(round, president)
    share = president.shares_of(regional).reject(&:president).first
    act!(round, Engine::Action::SellShares.new(president, shares: [share], percent: 10))
    act!(round, Engine::Action::Pass.new(president))
    buyer = fund!(game, round.current_entity)
    cash = buyer.cash
    act!(round, Engine::Action::BuyShares.new(buyer, shares: regional.ipo_shares.first, percent: 10))

    expect(regional.share_price.price).to be < 75
    expect(cash - buyer.cash).to eq(75)
  end

  it 'sells treasury shares at share value once the par marker is removed (§10.7)' do
    convert!(round, regional)
    game.stock_market.move_down(regional)
    game.remove_major_par_markers!

    expect(regional.ipo_shares.first.price).to eq(regional.share_price.price)
  end

  it 'removes major par markers when the stock round ends (§10.7)' do
    round
    expect(game).to receive(:remove_major_par_markers!)

    game.next_round!
  end

  it 'stops players buying beyond 60% of a major (§10.2)' do
    convert!(round, regional)
    take_treasury_shares!(game, president, regional, 3)
    pass_until!(round, president)

    expect(president.percent_of(regional)).to eq(60)
    expect(step.can_buy?(president, regional.ipo_shares.first.to_bundle)).to be(false)
  end

  describe 'a treasury share bought before converting (§9.3 step 1)' do
    let(:treasury_share) { regional.ipo_shares.reject(&:president).first }

    def buy!(player, share)
      act!(round, Engine::Action::BuyShares.new(player, shares: share, percent: share.percent))
    end

    def convert_after_buying!
      buy!(president, treasury_share)
      act!(round, Engine::Action::Convert.new(regional))
    end

    it 'keeps the turn open with only Convert or Pass' do
      buy!(president, treasury_share)

      expect(round.current_entity).to eq(president)
      expect(step.actions(president)).to eq(['pass'])
      expect(step.actions(regional)).to eq(%w[convert pass])
      expect(step.pass_description).to eq('Pass (Convert)')
    end

    it 'converts at once and leaves no further purchase' do
      convert_after_buying!

      expect(regional.type).to eq(:major)
      expect(president.percent_of(regional)).to eq(30)
      expect(regional.ipo_shares.size).to eq(7)
      expect(round.current_entity).not_to eq(president)
    end

    it 'ends the turn on Pass without converting' do
      buy!(president, treasury_share)
      act!(round, Engine::Action::Pass.new(president))

      expect(regional.type).to eq(:regional)
      expect(round.current_entity).not_to eq(president)
    end

    it 'converts no other regional' do
      other = start_regional!(game, 'GWR', president)
      buy!(president, treasury_share)

      expect(step.actions(regional)).to eq(%w[convert pass])
      expect(step.actions(other)).to eq([])
    end

    it 'allows it for the last treasury share' do
      take_treasury_shares!(game, others.first, regional, 1)
      convert_after_buying!

      expect(regional.type).to eq(:major)
      expect(regional.ipo_shares.size).to eq(6)
    end

    it "allows it for the president's reserved share" do
      game.reserve_share!(regional)
      take_treasury_shares!(game, others.first, regional, 1)
      convert_after_buying!

      expect(regional.type).to eq(:major)
      expect(president.percent_of(regional)).to eq(30)
    end

    it 'allows it when the share reaches the certificate limit' do
      regional
      allow(game).to receive(:cert_limit).and_return(game.num_certs(president) + 1)
      convert_after_buying!

      expect(regional.type).to eq(:major)
    end

    it 'ends the turn after a sale' do
      major = start_major!(game, 'PLM', president)
      take_treasury_shares!(game, president, major, 1)
      share = regional.ipo_shares.reject(&:president).first
      sold = president.shares_of(major).reject(&:president).first
      act!(round, Engine::Action::SellShares.new(president, shares: [sold], percent: 10))
      buy!(president, share)

      expect(round.current_entity).not_to eq(president)
    end

    it "ends the turn on a share of another president's regional, even at 50%" do
      target = start_regional!(game, 'GWR', others.first)
      take_treasury_shares!(game, president, target, 1)
      buy!(president, target.ipo_shares.first)

      expect(president.percent_of(target)).to eq(50)
      expect(round.current_entity).not_to eq(president)
    end

    it "ends the turn on the president's share of a parred regional" do
      target = game.corporation_by_id('GWR')
      game.par_corporation(target, cell(game, 60, :par))
      target.ipoed = true
      fund!(game, president)
      buy!(president, target.presidents_share)

      expect(target.president?(president)).to be(true)
      expect(round.current_entity).not_to eq(president)
    end

    it 'ends the turn on a share of a major' do
      major = start_major!(game, 'PLM', president)
      buy!(president, major.ipo_shares.first)

      expect(round.current_entity).not_to eq(president)
    end

    def auto_buy!(goal)
      regional
      program = Engine::Action::ProgramBuyShares.new(
        president, corporation: regional, until_condition: goal, auto_pass_after: false
      )
      game.process_action(program, add_auto_actions: true).maybe_raise!
    end

    it 'leaves Convert or Pass to the player when Auto Buy reaches its goal with that share' do
      auto_buy!(3)

      expect(president.percent_of(regional)).to eq(75)
      expect(game.programmed_actions[president]).to be_empty
      expect(round.current_entity).to eq(president)
      expect(step.actions(president)).to eq(['pass'])
      expect(step.actions(regional)).to eq(%w[convert pass])
    end

    it 'does not leave Auto Buy short of its goal waiting on the open turn' do
      auto_buy!(4)

      expect(president.percent_of(regional)).to eq(75)
      expect(regional.type).to eq(:regional)
      expect(round.current_entity).not_to eq(president)
    end
  end
end
