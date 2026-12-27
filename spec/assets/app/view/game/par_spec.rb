# frozen_string_literal: true

require 'spec_helper'
require 'view/game/par'

describe View::Game::Par do
  def render_buttons(game, corporation)
    game.singleton_class.send(:public, :par_price_str)
    nodes = []
    component = described_class.new(nil, game: game, corporation: corporation)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    component.render
    nodes.select { |tag, _, _| tag == 'button.small.par_price' }.map { |_, _, children| children }
  end

  def stock_round!(game)
    game.instance_variable_set(:@round, game.stock_round)
  end

  def buy_company!(game, player, company)
    company.owner = player
    player.companies << company
    game.after_buy_company(player, company, company.value)
  end

  def frost_pending_par_game(cash)
    game = Engine::Game::GFrost1831::Game.new(%w[a b c], id: 1)
    player = game.players.first
    player.spend(player.cash - cash, game.bank)
    game.players.size.times { game.process_action(Engine::Action::Pass.new(game.current_entity)) }
    company = game.company_by_id('PGJ')
    game.process_action(Engine::Action::Bid.new(player, company: company, price: company.value))
    [game, game.corporation_by_id('GJ')]
  end

  it 'keeps the counts when the player holds no shares of the corporation' do
    game = Engine::Game::G1830::Game.new(%w[a b c], seed: 42)
    player = game.players.first
    player.set_cash(510, game.bank)
    stock_round!(game)

    expect(render_buttons(game, game.corporation_by_id('CPR'))).to eq(
      ['$67 (6 L)', '$71 (6 L)', '$76 (6 L)', '$82 (6 L)', '$90 (5)', '$100 (5)']
    )
  end

  it "counts the president's share received with the 1830 B&O private" do
    game = Engine::Game::G1830::Game.new(%w[a b c], seed: 42)
    player = game.players.first
    corporation = game.corporation_by_id('B&O')
    player.set_cash(510, game.bank)
    buy_company!(game, player, game.company_by_id('BO'))

    expect(player.num_shares_of(corporation)).to eq(2)
    expect(render_buttons(game, corporation)).to eq(
      ['$67 (6 L)', '$71 (6 L)', '$76 (6 L)', '$82 (6 L)', '$90 (6 L)', '$100 (6 L)']
    )
  end

  it 'counts the president and ordinary shares received with the 1828 CPR private' do
    game = Engine::Game::G1828::Game.new(%w[a b c], seed: 42)
    player = game.players.first
    corporation = game.corporation_by_id('CPR')
    player.set_cash(300, game.bank)
    buy_company!(game, player, game.company_by_id('CPR'))

    expect(player.num_shares_of(corporation)).to eq(3)
    expect(render_buttons(game, corporation)).to eq(['$67 (6 L)', '$71 (6 L)', '$79 (6 L)'])
  end

  it 'counts an ordinary share received with the 1830 CA private before parring PRR' do
    game = Engine::Game::G1830::Game.new(%w[a b c], seed: 42)
    player = game.players.first
    corporation = game.corporation_by_id('PRR')
    player.set_cash(510, game.bank)
    buy_company!(game, player, game.company_by_id('CA'))
    stock_round!(game)

    expect(player.num_shares_of(corporation)).to eq(1)
    expect(render_buttons(game, corporation)).to eq(
      ['$67 (6 L)', '$71 (6 L)', '$76 (6 L)', '$82 (6 L)', '$90 (6 L)', '$100 (6 L)']
    )
  end

  it 'counts shares already held near and at the limit without exceeding it' do
    game = Engine::Game::G1830::Game.new(%w[a b c], seed: 42)
    player = game.players.first
    corporation = game.corporation_by_id('PRR')
    shares = corporation.shares.reject(&:president).take(5)
    game.share_pool.transfer_shares(Engine::ShareBundle.new(shares), player, price: 0)
    player.set_cash(180, game.bank)
    stock_round!(game)

    expect(player.num_shares_of(corporation)).to eq(5)
    expect(render_buttons(game, corporation)).to eq(
      ['$67 (6 L)', '$71 (6 L)', '$76 (6 L)', '$82 (6 L)', '$90 (6 L)']
    )

    more = corporation.shares.reject(&:president) - shares
    game.share_pool.transfer_shares(Engine::ShareBundle.new(more.take(1)), player, price: 0)

    expect(player.num_shares_of(corporation)).to eq(6)
    expect(render_buttons(game, corporation)).to eq(
      ['$67 (6 L)', '$71 (6 L)', '$76 (6 L)', '$82 (6 L)', '$90 (6 L)']
    )
  end

  it 'counts 20% shares toward the limit and marks the limit' do
    game = Engine::Game::G18VA::Game.new(%w[a b c], seed: 1)
    player = game.players.first
    corporation = game.corporation_by_id('C&O')
    game.share_pool.transfer_shares(corporation.shares[1].to_bundle, player, price: 0)
    player.set_cash(150, game.bank)
    stock_round!(game)

    expect(player.num_shares_of(corporation)).to eq(1)
    expect(render_buttons(game, corporation)).to eq(['$70 (3 L)', '$75 (3 L)'])

    player.set_cash(400, game.bank)

    expect(render_buttons(game, game.corporation_by_id('SR'))).to eq(
      ['$70 (3 L)', '$75 (3 L)', '$82 (3 L)', '$90 (3 L)', '$100 (3 L)']
    )
  end

  it 'marks the limit for 25% shares' do
    game = Engine::Game::G18CZ::Game.new(%w[a b c], seed: 1)
    player = game.players.first
    player.set_cash(300, game.bank)
    stock_round!(game)

    expect(render_buttons(game, game.corporation_by_id('EKJ'))).to eq(
      ["50\u00a0K (3 L)", "55\u00a0K (3 L)", "60\u00a0K (3 L)", "65\u00a0K (3 L)", "70\u00a0K (3 L)"]
    )
  end

  it "counts the target's shares when 1871 pars for the Union Bank" do
    game = Engine::Game::G1871::Game.new(%w[a b c], seed: 1)
    game.init_tranches([[nil], [nil, nil], [nil, nil, nil]])
    player = game.players.first
    union_bank_company = game.company_by_id('UB')
    union_bank_company.owner = player
    player.companies << union_bank_company
    player.set_cash(200, game.bank)
    game.union_bank.set_cash(100, game.bank)
    corporation = game.random_corporation
    stock_round!(game)

    expect(game.union_bank.num_shares_of(corporation)).to eq(1)
    expect(render_buttons(game, corporation)).to eq(
      ['$58 (3)', '$65 (3)', '$74 (2)', '$80 (2)', '$58 (6 L)', '$65 (5)', '$74 (5)', '$80 (4)']
    )
  end

  it 'renders Rolling Stock IPO pars with a company as the acting entity' do
    game = Engine::Game::GRollingStock::Game.new(%w[a b c], seed: 1)
    player = game.players.first
    company = game.companies.max_by(&:value)
    company.owner = player
    player.companies << company
    player.set_cash(100, game.bank)
    game.instance_variable_set(:@round, game.ipo_round)
    corporation = game.corporations.find { |c| !c.ipoed }

    expect(render_buttons(game, corporation)).to eq(['$28', '$31', '$34', '$37', '$41', '$45'])
  end

  it 'does not count the Frost Grand Junction president share twice at 100' do
    game, corporation = frost_pending_par_game(300)

    expect(render_buttons(game, corporation)).to eq(
      ['£60 (5)', '£70 (4)', '£80 (3)', '£90 (3)', '£100 (3)']
    )
  end

  it 'does not count the Frost Grand Junction president share twice at 60' do
    game, corporation = frost_pending_par_game(130)

    expect(render_buttons(game, corporation)).to eq(['£60 (2)'])
  end

  it 'never shows fewer shares than held when Gotland available par cash is negative' do
    game = Engine::Game::GSystem18::Game.new(['a'], optional_rules: [:map_Gotland], seed: 1)
    game.assign_difficulty_level('hard')
    player = game.players.first
    corporation = game.corporations.find do |c|
      c.all_abilities.any? do |a|
        a.is_a?(Engine::Game::GSystem18::Gotland::FloatCost) && a.float_cost == 120
      end
    end
    game.share_pool.transfer_shares(corporation.shares[1].to_bundle, player, price: 0)
    player.set_cash(110, game.bank)
    stock_round!(game)

    expect(player.num_shares_of(corporation)).to eq(1)
    expect(game.round.active_step.available_par_cash(player, corporation, share_price: 50)).to eq(-10)
    expect(render_buttons(game, corporation)).to eq(['50 SEK (1)', '55 SEK (1)'])
  end
end
