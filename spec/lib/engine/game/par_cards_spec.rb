# frozen_string_literal: true

require 'spec_helper'

describe 'Market par price cards' do
  def new_game(title, players = nil)
    klass = Engine.game_by_title(title)
    players ||= Array.new(klass.meta::PLAYER_RANGE.min) { |index| "Player #{index + 1}" }
    klass.new(players, seed: 1)
  end

  def par!(game, corporation, price)
    game.par_corporation(corporation, price)
    corporation.ipoed = true
  end

  def par_price(game, value)
    game.stock_market.par_prices.find { |price| price.price == value }
  end

  def prices(game)
    game.market_par_rows.first.map { |price, _| price.price }
  end

  def parred_at(game, value)
    game.market_par_rows.first.find { |price, _| price.price == value }.last
  end

  it 'is on for titles whose shares are bought from the IPO at fixed par' do
    titles = %w[1830 1848 1889 1870 1850 1832 1862 18Uruguay] + ['Frost 1831']
    titles.each { |title| expect(new_game(title).market_par_rows).not_to be_empty, title }
  end

  it 'is off for market-price and minor-company titles' do
    titles = %w[1846 1817 1822 1867 1849 1866 18CZ 1840 1841 1812 1824 18Ardennes 18Cuba 18Mag
                18NewEngland] + ['1824 Cisleithania', '18NewEngland 2: Northern States', 'The Old Prince 1871']
    titles.each { |title| expect(new_game(title).market_par_rows).to be_empty, title }
  end

  it 'is off for titles that already draw a par chart' do
    %w[1837 1880].each { |title| expect(new_game(title).market_par_rows).to be_empty, title }
    expect(new_game('1880 Romania', %w[a b c]).market_par_rows).to be_empty
  end

  it 'lists 1830 par prices lowest first and shows railroads at their par' do
    game = new_game('1830')
    expect(prices(game)).to eq([67, 71, 76, 82, 90, 100])

    corporation = game.corporation_by_id('PRR')
    par!(game, corporation, par_price(game, 76))

    expect(parred_at(game, 76)).to eq([corporation])
  end

  it 'adds a par raised above the printed list for 1870' do
    game = new_game('1870')
    corporation = game.corporation_by_id('ATSF')
    par!(game, corporation, par_price(game, 100))
    corporation.par_price = game.stock_market.market.first.find { |price| price.price == 110 }

    expect(prices(game)).to eq([68, 72, 76, 82, 90, 100, 110])
    expect(parred_at(game, 110)).to eq([corporation])
  end

  it 'is still shown after the IPO sells out' do
    game = new_game('18TN')
    price = game.stock_market.par_prices.first
    game.corporations.each do |corporation|
      par!(game, corporation, price)
      game.share_pool.transfer_shares(Engine::ShareBundle.new(corporation.ipo_shares), game.players.first)
    end

    expect(game.corporations.flat_map(&:ipo_shares)).to be_empty
    expect(parred_at(game, price.price)).to eq(game.corporations)
  end

  it 'shows CGR on a 110 card' do
    game = new_game('1856')
    cgr = game.corporation_by_id('CGR')
    price = game.stock_market.market.flatten.compact.find { |cell| cell.price == 110 && cell.types.empty? }
    par!(game, cgr, price)

    expect(parred_at(game, 110)).to eq([cgr])
  end
end
