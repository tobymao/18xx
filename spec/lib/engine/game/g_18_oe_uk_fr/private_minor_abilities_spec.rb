# frozen_string_literal: true

require 'spec_helper'
require_relative '../g_18_oe/helpers'

describe 'G18OE UK-France scenario privates and minors (PB 6.1.5)' do
  include G18OESpecHelpers

  let(:klass) { Engine::Game::G18OEUKFR::Game }
  let(:game) { new_game(%w[a b c], klass: klass) }
  let(:player) { game.players.first }

  def city(id)
    game.hex_by_id(id).tile.cities.first
  end

  def advance_to_phase!(phase_name)
    game.phase.next! until game.phase.name == phase_name
    game.depot.depot_trains(clear: true)
  end

  describe 'Ponts et Chaussees' do
    it 'has no special ability' do
      expect(game.company_by_id('PeC').abilities).to be_empty
    end
  end

  describe 'Star Harbor and Central Circle pass-through tokens' do
    let(:shtc) { game.company_by_id('SHTC') }
    let(:cctc) { game.company_by_id('CCTC') }

    it 'offers Star Harbor a port city and refuses a non-port city and a metropolis' do
      expect(game.pass_through_hex?(shtc, game.hex_by_id('O28'))).to be(true)
      expect(game.pass_through_hex?(shtc, game.hex_by_id('N31'))).to be(false)
      expect(game.pass_through_hex?(shtc, game.hex_by_id('M28'))).to be(false)
    end

    it 'offers Central Circle Lille and refuses ports' do
      expect(game.pass_through_hex?(cctc, game.hex_by_id('N31'))).to be(true)
      expect(game.pass_through_hex?(cctc, game.hex_by_id('O28'))).to be(false)
    end

    it 'does not offer the scenario red-zone tiles' do
      %w[X23 P39 AE46].each do |id|
        hex = game.hex_by_id(id)
        expect(game.pass_through_hex?(shtc, hex)).to be(false)
        expect(game.pass_through_hex?(cctc, hex)).to be(false)
      end
    end
  end

  describe 'White Cliffs Ferry' do
    it 'keeps the reserved Lille ferry position' do
      expect(game.wcf_placeholder).not_to be_nil
      expect(city('N31').extra_tokens.map(&:type)).to eq([:neutral])
    end
  end

  describe 'Minor H' do
    let!(:h) { start_minor!(game, 'H', player, 'UK') }

    it 'reduces sea zones by one through Phase 6 and by two from Phase 7' do
      expect(game.sea_pool(h, game.phase)).to include(h: 1)

      game.phase.next! until game.phase.name == '7'

      expect(game.sea_pool(h, game.phase)).to include(h: 2)
    end

    it 'covers a Le Havre to Marseille crossing in Phase 7 that a 2+2 cannot make otherwise' do
      %w[O28 X33].each do |id|
        city(id).place_token(h, Engine::Token.new(h), free: true, check_tokenable: false)
      end
      game.clear_graph
      advance_to_phase!('7')
      train = game.trains.find { |t| t.name == '2+2' && !t.owner.is_a?(Engine::Corporation) }
      game.buy_train(h, train, :free)
      route = Engine::Route.new(game, game.phase, train, routes: [])
      route.routes = [route]
      chain = route.select(city('O28'), city('X33')).first
      route.connection_data << route.segment(chain, left: city('O28'))

      expect(game.sea_distance(route)).to eq(0)
      expect { route.revenue }.not_to raise_error

      h.remove_ability(h.abilities.first)
      game.clear_graph
      plain = Engine::Route.new(game, game.phase, train, routes: [])
      plain.routes = [plain]
      chain = plain.select(city('O28'), city('X33')).first
      plain.connection_data << plain.segment(chain, left: city('O28'))

      expect { plain.revenue }.to raise_error(Engine::RouteTooLong)
    end

    it 'passes the reduction to the major H merges into' do
      major = start_major!(game, 'LNWR', player)
      game.add_minor_charter!(h, major)

      expect(game.minor_h_reduction?(h)).to be(false)
      expect(game.minor_h_reduction?(major)).to be(true)
      expect(game.sea_pool(major, game.phase)).to include(h: 1)
    end
  end

  describe 'Minor K mail contract' do
    let(:k) { game.corporation_by_id('K') }
    let(:mail) { game.company_by_id('MAIL') }

    it 'belongs to K and pays nothing while K is unfloated' do
      expect(mail.owner).to eq(k)
      expect { game.payout_companies }.not_to(change { k.cash })
    end

    it 'pays £20, £40, £50 and £60 by phase' do
      start_minor!(game, 'K', player, 'UK')

      expect { game.payout_companies }.to change { k.cash }.by(20)
      expect(mail.revenue).to eq(20)

      { '3' => 40, '5' => 50, '7' => 60 }.each do |phase_name, revenue|
        game.phase.next! until game.phase.name == phase_name
        expect(mail.revenue).to eq(revenue)
      end
    end

    it 'moves to the major that merges K' do
      start_minor!(game, 'K', player, 'UK')
      major = start_major!(game, 'LNWR', player)
      game.add_minor_charter!(k, major)
      game.close_corporation(k, quiet: true)

      expect(mail.owner).to eq(major)
      expect { game.payout_companies }.to change { major.cash }.by(20)
    end
  end

  describe 'Minor M Pullmans' do
    let!(:m) { start_minor!(game, 'M', player, 'FR') }

    it 'has three Pullman cars in the Works' do
      expect(game.depot.upcoming.count { |t| game.pullman?(t) }).to eq(3)
    end

    it 'receives one free Pullman at Phase 4 and leaves two in the Works' do
      game.event_pullmans_available!

      expect(game.pullman(m)).not_to be_nil
      expect(game.depot.upcoming.count { |t| game.pullman?(t) }).to eq(2)
    end

    it 'receives the £15 royalty when a major buys a Pullman from the Works' do
      major = fund!(game, start_major!(game, 'LNWR', player), 500)
      advance_to_phase!('4')
      card = game.depot.upcoming.find { |t| game.pullman?(t) }
      round = operate_as!(enter_round!(game, game.operating_round(1)), major)
      step = round_step(round, Engine::Game::G18OE::Step::BuyTrain)
      major_cash = major.cash
      m_cash = m.cash

      step.process_buy_train(Engine::Action::BuyTrain.new(major, train: card, price: 150))

      expect(major.cash).to eq(major_cash - 150)
      expect(m.cash).to eq(m_cash + 15)
    end
  end
end
