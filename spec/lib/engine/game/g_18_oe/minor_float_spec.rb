# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE floating minors (§9.1)' do
  include G18OESpecHelpers

  let(:game) { new_game }
  let(:round) { enter_round!(game, game.stock_round) }
  let(:minors) { %w[A B C D E F G H J K L M].map { |id| game.corporation_by_id(id) } }

  def unused_minor
    minors.find { |m| !m.floated? && !m.owner }
  end

  def par_minor!(minor = unused_minor)
    player = round.current_entity
    give_company!(player, game.company_by_id(minor.id))
    fund!(game, minor, 120)
    price = round.active_step.get_par_prices(player, minor).first
    act!(round, Engine::Action::Par.new(player, corporation: minor, share_price: price))
    minor
  end

  def home!(minor, city)
    act!(round, Engine::Action::PlaceToken.new(minor, city: city, slot: 0))
    minor
  end

  def float_in!(zone)
    minor = par_minor!
    home!(minor, game.home_token_locations(minor).find { |h| game.region_for_hex(h) == zone }.tile.cities.first)
  end

  def float_at!(hex_id)
    home!(par_minor!, game.hex_by_id(hex_id).tile.cities.first)
  end

  def candidates(minor = unused_minor)
    game.home_token_locations(minor).map(&:id)
  end

  it 'does not let a player with an unfloated minor pass (§8.2)' do
    player = round.current_entity
    give_company!(player, game.company_by_id('A'))

    expect(round.active_step.actions(player)).to eq(%w[par choose])
  end

  it 'closes the minor company and gives its owner the whole charter' do
    player = round.current_entity
    minor = par_minor!

    expect(game.company_by_id(minor.id)).to be_closed
    expect(player.percent_of(minor)).to eq(100)
    expect(minor).to be_floated
  end

  it "keeps private D on Minor D's charter (§15.4)" do
    minor = par_minor!(game.corporation_by_id('D'))
    private_d = game.company_by_id('D')

    expect(private_d).not_to be_closed
    expect(private_d.owner).to eq(minor)
    expect(minor.companies).to include(private_d)
  end

  it 'has the minor place its home token next' do
    minor = par_minor!

    expect(round.active_step).to be_a(Engine::Game::G18OE::Step::HomeToken)
    expect(round.active_step.current_entity).to eq(minor)
  end

  it 'offers every affordable home token location directly (§9.1)' do
    minor = par_minor!
    step = round.active_step
    locations = game.home_token_locations(minor)

    expect(locations).not_to be_empty
    expect(locations.map { |hex| game.region_for_hex(hex) }.uniq).to match_array(%w[UK PHS FR AH IT SP SC RU])
    expect(locations.all? { |hex| step.available_hex(minor, hex) }).to be(true)
  end

  it 'shows the track rights zone table with home token costs and availability (Table 1)' do
    legend = game.map_legend('#000000')

    expect(legend[1].map { |cell| cell[:text] }).to eq(['Track Rights Zone', 'Home Token', 'Available'])
    expect(legend.drop(2).map { |row| row.map { |cell| cell[:text] } }).to eq(
      [
        ['United Kingdom (UK)', '£40', '2'],
        ['Prussia, Holland, Switzerland (PHS)', '£40', '2'],
        ['France, Belgium (FR)', '£20', '2'],
        ['Austria-Hungary (AH)', '£20', '2'],
        ['Italy (IT)', '£10', '2'],
        ['Spain, Portugal (SP)', '£10', '2'],
        ['Sweden, Norway, Denmark (SC)', '£10', '2'],
        ['Russia (RU)', '£10', '2'],
      ]
    )
  end

  it 'updates the track rights zone table when a minor claims a zone' do
    float_in!('FR')

    rows = game.map_legend('#000000').drop(2).to_h { |row| [row.first[:text], row.map { |cell| cell[:text] }] }

    expect(rows['France, Belgium (FR)']).to eq(['France, Belgium (FR)', '£20', '1'])
  end

  it 'shows the track rights zone table during the Regional/Minor RR Phase (§5.1.3)' do
    expect(game.major_phase?).to be(false)
    expect(game.show_map_legend?).to be(true)
    expect(game.map_legend('#000000')[1].map { |cell| cell[:text] })
      .to eq(['Track Rights Zone', 'Home Token', 'Available'])

    allow(game).to receive(:major_phase?).and_return(true)

    expect(game.show_map_legend?).to be(true)
    expect(game.map_legend('#000000')[1].map { |cell| cell[:text] }).to eq(['Limited Asset', 'Remaining'])
  end

  it 'charges the home token at the track rights chit cost (Table 1)' do
    game.hexes.each { |hex| hex.tile.patronage = nil }
    costs = { 'UK' => 40, 'PHS' => 40, 'FR' => 20, 'AH' => 20, 'IT' => 10, 'SP' => 10, 'SC' => 10, 'RU' => 10 }
    paid = costs.keys.to_h { |zone| [zone, 120 - float_in!(zone).cash] }

    expect(paid).to eq(costs)
  end

  it 'claims a chit from the chosen zone' do
    minor = float_in!('FR')

    expect(game.minor_floated_regions[minor.id]).to eq('FR')
    expect(game.minor_available_regions['FR']).to eq(1)
  end

  it 'closes a zone once both of its chits are taken' do
    2.times { float_in!('IT') }
    fund!(game, unused_minor, 120)

    expect(game.minor_available_regions).not_to have_key('IT')
    expect(game.home_token_locations(unused_minor).map { |h| game.region_for_hex(h) }).not_to include('IT')
  end

  it 'removes the remaining UK, France and Prussia chits when the fourth is taken' do
    %w[UK UK FR].each { |zone| float_in!(zone) }

    expect(game.minor_available_regions.keys).to include('FR', 'PHS')

    float_in!('PHS')

    expect(game.minor_available_regions.keys & %w[UK FR PHS]).to eq([])
  end

  it 'refuses a home city in a closed zone' do
    fund!(game, unused_minor, 120)
    italian = game.home_token_locations(unused_minor).select { |h| game.region_for_hex(h) == 'IT' }
    2.times { float_in!('IT') }
    minor = par_minor!

    expect { home!(minor, italian.last.tile.cities.first) }.to raise_error(Engine::GameError, /Region IT is not available/)
  end

  it 'never offers a metropolis' do
    expect(candidates & %w[A56 B41 C74 F87 K26 M28 M50 Q30 R55 Y14 AA82 AB51]).to eq([])
  end

  it 'never offers a Balkan or Ottoman city' do
    expect(candidates & %w[S76 W64 W74 Y70 AA62 AB69 AD79 AE72 AA82]).to eq([])
  end

  it 'never offers the home city of a regional in play' do
    homes = game.corporations.select { |c| c.type == :regional }.map(&:coordinates)

    expect(candidates & homes).to eq([])
  end

  it 'never offers a city that already holds another minor' do
    holder = game.corporation_by_id('A')
    game.hex_by_id('A64').tile.cities.first.place_token(holder, holder.tokens.first, free: true)

    expect(candidates(game.corporation_by_id('B'))).not_to include('A64')
  end

  it 'gives Nancy the France chit' do
    minor = float_at!('Q38')

    expect(game.minor_floated_regions[minor.id]).to eq('FR')
  end

  it 'gives Dresden the Prussia chit (§9.1 example)' do
    minor = float_at!('O52')

    expect(game.minor_floated_regions[minor.id]).to eq('PHS')
  end

  it 'adds the minor to the end of the operating order' do
    minor = float_in!('SP')

    expect(game.minor_regional_order.last).to eq(minor)
  end

  it 'leaves the £20 token on the charter (§6.2)' do
    minor = float_in!('SP')

    expect(minor.tokens.reject(&:used).map(&:price)).to eq([20])
  end

  it 'leaves the minor without a par, share price or stock market token (§6.2)' do
    minor = par_minor!

    expect(minor.par_price).to be_nil
    expect(minor.share_price).to be_nil
    expect(game.stock_market.market.flatten.compact.flat_map(&:corporations)).not_to include(minor)
  end

  it 'values the minor charter at its face value of £120 (§6.2)' do
    player = round.current_entity
    minor = unused_minor
    give_company!(player, game.company_by_id(minor.id))
    before = game.player_value(player)
    par_minor!(minor)

    expect(minor.presidents_share.price).to eq(120)
    expect(game.player_value(player)).to eq(before - game.company_by_id(minor.id).value + 120)
  end

  it 'ignores a par price carried by the Float action (§6.2)' do
    player = round.current_entity
    minor = unused_minor
    give_company!(player, game.company_by_id(minor.id))
    fund!(game, minor, 120)
    act!(round, Engine::Action::Par.new(player, corporation: minor, share_price: cell(game, 90, :par)))

    expect(minor.par_price).to be_nil
    expect(minor.share_price).to be_nil
    expect(minor.presidents_share.price).to eq(120)
  end

  describe 'home token of a minor with too little cash (§9.1)' do
    def float_poor!(treasury)
      game.hexes.each { |hex| hex.tile.patronage = nil }
      player = round.current_entity
      minor = unused_minor
      give_company!(player, game.company_by_id(minor.id))
      fund!(game, minor, treasury) if treasury.positive?
      price = round.active_step.get_par_prices(player, minor).first
      act!(round, Engine::Action::Par.new(player, corporation: minor, share_price: price))
      minor
    end

    def city_in(zone, minor)
      game.hexes.find do |hex|
        game.region_for_hex(hex) == zone && hex.tile.cities.any? { |city| city.tokenable?(minor, free: true) } &&
          game.minor_available_regions.key?(zone) && !game.metropolis_hex?(hex) &&
          !game.class::MINOR_EXCLUDED_HOME_CITIES.include?(hex.coordinates) &&
          !game.railroad_home_hexes.include?(hex.coordinates) && !game.minor_tokened?(hex)
      end.tile.cities.first
    end

    it 'offers only zones the minor can afford' do
      minor = float_poor!(15)
      zones = round.pending_tokens.first[:hexes].map { |hex| game.region_for_hex(hex) }.uniq

      expect(minor.cash).to eq(15)
      expect(zones).not_to be_empty
      expect(zones - %w[IT SP SC RU]).to eq([])
    end

    it 'rejects a zone the minor cannot afford' do
      minor = float_poor!(15)
      player = minor.owner
      player_cash = player.cash
      city = city_in('UK', minor)

      expect { home!(minor, city) }.to raise_error(Engine::GameError, /cannot afford the £40 UK track rights/)
      expect(game.minor_floated_regions[minor.id]).to be_nil
      expect(minor.cash).to eq(15)
      expect(player.cash).to eq(player_cash)
    end

    it 'floats in a zone that costs exactly its treasury' do
      minor = float_poor!(20)
      player = minor.owner
      player_cash = player.cash

      home!(minor, city_in('FR', minor))

      expect(minor.cash).to eq(0)
      expect(game.minor_floated_regions[minor.id]).to eq('FR')
      expect(player.cash).to eq(player_cash)
    end

    it 'offers only the cheapest open zones when it can afford none' do
      minor = float_poor!(5)
      locations = game.home_token_locations(minor)

      expect(locations).not_to be_empty
      expect(locations.map { |hex| game.region_for_hex(hex) }.uniq).to match_array(%w[IT SP SC RU])
      expect(locations.map { |hex| game.track_rights_cost(game.region_for_hex(hex)) }.uniq).to eq([10])
      expect(round.pending_tokens.first[:hexes]).to match_array(locations)
    end

    it 'pays the shortfall from the president when it cannot afford the cheapest zone' do
      minor = float_poor!(5)
      player = minor.owner
      player_cash = player.cash

      home!(minor, city_in('IT', minor))

      expect(minor.cash).to eq(0)
      expect(player.cash).to eq(player_cash - 5)
      expect(game.minor_floated_regions[minor.id]).to eq('IT')
      expect(game.log.map(&:message)).to include("#{player.name} pays £5 of #{minor.name}'s £10 IT track rights")
    end

    it 'rejects a dearer zone when it can afford none' do
      minor = float_poor!(5)
      player = minor.owner
      player_cash = player.cash

      expect { home!(minor, city_in('UK', minor)) }
        .to raise_error(Engine::GameError, /cannot afford the £40 UK track rights/)
      expect(game.minor_floated_regions[minor.id]).to be_nil
      expect(minor.cash).to eq(5)
      expect(player.cash).to eq(player_cash)
    end

    it 'offers only affordable zones and charges the president nothing when it can afford one' do
      minor = float_poor!(10)
      player = minor.owner
      player_cash = player.cash
      zones = round.pending_tokens.first[:hexes].map { |hex| game.region_for_hex(hex) }.uniq

      expect(zones).not_to be_empty
      expect(zones - %w[IT SP SC RU]).to eq([])

      home!(minor, city_in('IT', minor))

      expect(minor.cash).to eq(0)
      expect(player.cash).to eq(player_cash)
      expect(game.minor_floated_regions[minor.id]).to eq('IT')
    end
  end
end
