# frozen_string_literal: true

require 'spec_helper'
require 'assets'

TEST_CASES = [
  ['1889',
   314,
   [[6, 'stock_round', ['Pass (Share)', 'Share Price Change', 'Each share sold']],
    [13, 'float', 'KO receives ¥700'],
    [21, 'lay_track', '1889: Phase 2 - Operating Round 1.1 (of 1) - Lay/Upgrade Track'],
    [23, 'buy_train',
     ['KO must buy an available train',
      '!!Player 1 must contribute']],
    [48, 'run_routes', '1889: Phase 2 - Operating Round 2.1 (of 1) - Run Routes'],
    [49, 'dividends', '1889: Phase 2 - Operating Round 2.1 (of 1) - Pay or Withhold Dividends'],
    [80,
     'buy_company',
     ['1889: Phase 3 - Operating Round 3.1 (of 1) - Buy Companies',
      'Owning corporation may ignore building cost for mountain hexes']],
    [83,
     'track_and_buy_company',
     ['1889: Phase 3 - Operating Round 3.1 (of 1) - Lay/Upgrade Track',
      'Show companies from other players']],
    [89,
     'special_track',
     ['1889: Phase 3 - Operating Round 3.1 (of 1) - Lay Track for Ehime Railway',
      'Blocks C4 while owned by a player.']],
    [338, 'discard_train', 'Discard Trains'],
    [349, 'buy_train_emr', 'TR must buy an available train'],
    [448,
     'buy_train_emr_shares',
     ['KO has ¥582',
      'Player 1 must contribute ¥518 for KO to afford a train from the Depot',
      'Player 1 has ¥74 in cash',
      'Player 1 has ¥650 in sellable shares',
      'Player 1 must sell shares to raise at least ¥444',
      '!!Bankruptcy']],
    [nil, 'endgame', '1889: Phase D - Operating Round 7.1 (of 3) - Game Over - Bankruptcy']]],
  ['1882',
   5236,
   [[399, 'sc_home_token', '1882: Phase 4 - Stock Round 6 - Place Home Token'],
    [229, 'qll_home_token', '1882: Phase 3 - Operating Round 4.1 (of 1) - Place Home Token'],
    [370, 'nwr_place_token', '1882: Phase 4 - Operating Round 5.2 (of 2) - NWR: Place Token'],
    [371, 'nwr_lay_track', '1882: Phase 4 - Operating Round 5.2 (of 2) - NWR: Lay Track']]],
  ['1846',
   3099,
   [[0, 'draft', '1846: Phase I - Draft Round 1 - Draft Companies'],
    [18, 'draft', 'Mail Contract'],
    [49,
     'lay_track_or_token',
     ['1846: Phase I - Operating Round 1.1 (of 2) - Place a Token or Lay Track',
      # Minor charter stuff
      'Michigan Southern', 'Trains', '2', 'Cash', 'C15', '$60']],
    [74,
     'issue_shares',
     ['1846: Phase I - Operating Round 1.1 (of 2) - Place a Token or Lay Track',
      'Issue', '1 ($50)', '2 ($100)', '3 ($150)', '4 ($200)']],
    [94,
     'dividend',
     ['Pay or Withhold Dividends',
      '2 right',
      '1 right',
      '1 left']],
    [142,
     'assign',
     ['1846: Phase II - Operating Round 2.1 (of 2) - Assign Steamboat Company',
      'Player 4 may assign Steamboat Company to a new hex and/or corporation or minor.',
      'Add a bonus to the value of one port city']],
    [nil, 'endgame', '1846: Phase IV - Operating Round 6.2 (of 2) - Game Over - Bank Broken']]],
  ['1846', 'hs_cvjhogoy_1599504419', [[49, 'buy_train_emr_shares', 'has $60 in sellable shares']]],
  ['1846', 'hs_sudambau_1600037415', [[37, 'buy_train', ['GT has $280', '!!can issue shares']]]],
  ['1846',
   'hs_sudambau_1600037415',
   [[60,
     'buy_train_bankrupt',
     ['B&amp;O has $0',
      'Player 3 must contribute $160 for B&amp;O to afford a train from the Depot.',
      'Player 3 has $15',
      'Player 3 has $0 in sellable shares',
      'Player 3 does not have enough liquidity to contribute towards B&amp;O buying a '\
      'train from the Depot. B&amp;O must buy a train from another corporation, or Player 3 '\
      'must declare bankruptcy.',
      'Declare Bankruptcy']]]],
  ['18AL',
   4714,
   [[nil, 'endgame', '18AL: Phase 5 - Operating Round 7.2 (of 3) - Game Over - Company hit max stock value']]],
  ['18TN',
   7818,
   [[nil, 'endgame', '18TN: Phase 8 - Operating Round 8.2 (of 3) - Game Over - Bank Broken']]],
  ['18EU',
   74_045,
   [[502,
     'final_exchange',
     ['18EU: Phase 5 - FinalExchange Round 4', 'Discard Minor', '!!id="pass"']]]],
  ['18MS',
   14_375,
   [[nil, 'endgame', '18MS: Phase D - Operating Round 10 (of 10) - Game end after OR 10 - Game Over']]],
  ['18MEX',
   13_315,
   [[265,
     'merge',
     ['Merge',
      'Decline',
      'Corporations that can merge with NdM']]]],
  ['18MEX',
   17_849,
   [[nil, 'endgame', '18MEX: Phase 4D - Operating Round 4.2 (of 2) - Game Over - Bankruptcy']]],
  ['1817',
   20_758,
   [[369,
     'choose_corp_size',
     ['1817: Phase 3 - Stock Round 2 - Buy or Sell Shares',
      'Strasburg Railroad',
      'Loans', '0/2',
      'Number of Shares:', '2', '5']]]],
  ['1817',
   15_528,
   [[196,
     'merge',
     ['Convert',
      'Merge',
      'Grand Trunk Western Railroad',
      'Corporations that can merge with A&amp;S']],
    [205, 'offer', ['Offer for Sale', 'Warren &amp; Trumbull Railroad']],
    [383,
     'merge_with_other_players',
     ['Convert',
      'Merge',
      'Pittsburgh, Shawmut and Northern Railroad',
      'Corporations that can merge with J']],
    [1502,
     'stock',
     ['Stock Round 7',
      'Final phase was reached',
      'buys a 10% share of Bess from the market for $165']]]],
  ['1817',
   16_852,
   [[889, 'cash_crisis', ['Player 2 owes the bank $294 and must raise cash if possible.']]]],
  ['1817',
   16_281,
   [[809,
     'buy_sell_post_conversion',
     ['Merger Round 4.2 (of 2) - Buy/Sell Shares Post Conversion',
      'New York, Susquehanna and Western Railway']]]],
  ['1817NA',
   25_351,
   [[nil, 'endgame', '1817NA: Phase 7 - Acquisition Round 5.1 (of 2) - Game Over - Bankruptcy']]],
  ['18Chesapeake',
   1905,
   [[153, 'blocking_special_track', ['Lay Track for Columbia - Philadelphia Railroad']]]],
  ['18Chesapeake',
   22_383,
   [[56, 'removing_share_from_market',
     ['Stock Round 3 - Sell then Buy Shares',
      'Player 2 removes a 10% share of SRR from the game',
      'Player 2 buys a 10% share of SRR from the market for $95']]]],
  ['18CO',
   22_032,
   [[309,
     'corporate_share_buy',
     ['Pass (Share Buy)',
      'Buy Market Share',
      'Buy DPAC Share',
      'Buy CM Share']],
    [315,
     'corporate_share_sale',
     ['Pass (Share Sale)',
      'Kansas Pacific Railway',
      'Sell 1 ($40)',
      'Sell 2 ($80)',
      'Sell 3 ($120)']],
    [nil, 'pass', ['18CO: Phase 7 - Operating Round 6.2 (of 2) - Game Over - Bank Broken']]]],
  ['1867',
   21_268,
   [[531,
     'mid_convert',
     ['Choose Major Corporation']],
    [533,
     'buy_shares_post_merge',
     ['Buy Shares Post Merge',
      'Buy Treasury Share']],
    [698,
     'major_nationalize',
     ['Nationalize Major',
      'Choose if Major is nationalized',
      'Grand Trunk Railway']],
    [nil,
     'endgame',
     ['Operating Round 6.3 (of 3) - Game Over']]]],
  ['1860',
   19_354,
   [[215,
     'stock_round_1',
     ['!!<div>Fishbourne Ferry Company',
      '<div>Cowes Marina and Harbour',
      '<div>Brading Harbour Company']],
    [350,
     'stock_round_2',
     ['<div>Fishbourne Ferry Company',
      '<div>Cowes Marina and Harbour',
      '<div>Brading Harbour Company']],
    [444,
     'stock_round_3',
     ['<div>Fishbourne Ferry Company',
      '!!<div>Cowes Marina and Harbour',
      '!!<div>Brading Harbour Company']],
    [nil,
     'endgame',
     ['1860: Phase 9 - Operating Round 8.4 (Nationalization) - Game Over - Nationalization complete']]]],

  ['1822CA',
   2,
   [[nil,
     'endgame',
     ['GWR (P10) places a token on N16 (Winnipeg)',
      'P10 (Winnipeg Station) closes',
      '1822CA: Phase 7 - Operating Round 8.1 (of 2) - Game Over']]]],
  ['1868 Wyoming',
   144_719,
   [[433,
     'double headed trains',
     ['Operating Round 3.2 (of 2)',
      '3+2 [5+4]']]]],
  ['1841',
   132_002,
   [[939,
     'endgame',
     ['1841: Phase 8 - Operating Round 7.1 (of 3) - Game Over - Company hit max stock value']]]],
  ['18NY',
   108_746,
   [[130,
     'stock',
     ['Stock Round 3',
      '10 receives $110 in its Treasury']]]],
  ['1837',
   '1837_game_end_bank',
   [[821, 'exchange_round', 'Exchange Round before Operating Round 8.2']]],
].freeze

AUTO_ACTIONS_TEST_CASES = [
  ['1889',
   314,
   [[7, 'buy_to_float', [
    'Auto Buy Shares',
    'KO',
    'Unconditionally Buy',
   ]]],
   ['1817',
    15_528,
    [[141, 'merger', [
      'Auto Pass in Mergers',
      'A&S',
      'Merger and Conversion Round',
    ]]]]],
].freeze

describe 'Assets' do
  before(:all) do
    @subject = Assets.new
    @assets_by_titles = {}
  end

  subject { @subject }

  def assets_for(titles)
    return subject if @assets_by_titles.key?(:all)

    @assets_by_titles[titles] ||= titles == :all ? subject : Assets.new
  end

  def render(titles: :all, **needs)
    assets_for(titles).html('assets/app/app.rb', titles: titles, **needs)
  end

  def run_1889_script(body, action: nil)
    data = JSON.parse(File.read('public/fixtures/1889/314.json')).merge('loaded' => true)
    yield data if block_given?
    script = <<~RUBY
      # backtick_javascript: true
      require 'app'
      require_tree 'engine/game/g_1889'
      `globalThis.URLSearchParams = function() { this.get = function(key) { return key == 'action' ? #{action.to_json} : null } }`
      game_data = JSON.parse(#{data.to_json.inspect})
      #{body}
    RUBY
    subject.context(['1889']).eval(Opal.compile(script))
  end

  describe '#lib_metadata' do
    it 'compiles title views into the title build instead of the app build' do
      frost_title_view = 'view/game/titles/g_frost_1831/influence_arena.rb'
      railway_title_view = 'view/game/titles/g_1858/private_railway.rb'

      app_files = subject.lib_metadata('', 'assets/app').keys
      expect(app_files).not_to include(frost_title_view, railway_title_view)
      expect(subject.lib_metadata(nil, nil, game: 'g_frost_1831').keys)
        .to include(frost_title_view, 'engine/game/g_frost_1831/game.rb')
      expect(subject.lib_metadata(nil, nil, game: 'g_1858').keys)
        .to include(railway_title_view, 'engine/game/g_1858/game.rb')
    end
  end

  describe 'pressing Back' do
    def game_data_after_back(saved_state)
      script = <<~RUBY
        # backtick_javascript: true
        require 'app'
        connection = Object.new
        connection.define_singleton_method(:get) { |*_args| nil }
        app = App.new(nil, app_route: '/about', connection: connection, game_data: { id: 1, actions: [1, 2] })
        app.html
        `window.onpopstate({ state: #{saved_state.to_json} })`
        app.store[:game_data].to_n
      RUBY
      assets_for([]).context([]).eval(Opal.compile(script))
    end

    it 'keeps the current data of the open game instead of the older saved copy' do
      expect(game_data_after_back({ id: 1, actions: [1] })).to include('id' => 1, 'actions' => [1, 2])
    end

    it 'restores the saved copy of another game' do
      expect(game_data_after_back({ id: 2, actions: [1] })).to eq('id' => 2, 'actions' => [1])
    end

    it 'clears the game when nothing was saved' do
      expect(game_data_after_back(nil)).to eq({})
    end
  end

  describe '#html' do
    it 'renders logged out' do
      expect(render).to include('18xx.Games')
    end

    it 'renders home logged in' do
      expect(render(user: { name: 'toby', settings: { consent: true } })).to include('Profile (toby)')
    end

    it 'consent logged in' do
      expect(render(user: { name: 'toby' })).to include('I agree to the privacy policy')
    end

    it 'renders about' do
      expect(render(app_route: '/about')).to include('created and maintained')
    end

    it 'renders tiles' do
      expect(render(app_route: '/tiles/all')).to include('Generic Map Hexes')

      expect(render(app_route: '/tiles/57')).to include('57')

      expect(render(app_route: '/tiles/18Chesapeake/all')).to include('I9')

      expect(render(app_route: '/tiles/18Chesapeake/I9')).to include('I9')
      expect(render(app_route: '/tiles/18Chesapeake/X1')).to include('X1')
      x2_x3 = render(app_route: '/tiles/18Chesapeake/X2+X3')
      expect(x2_x3).to include('X2')
      expect(x2_x3).to include('X3')

      aggregate_failures 'location name for all stop types' do
        with_loc_names = render(app_route: '/tiles/18Chesapeake/B2+H6+K3')
        %w[B2 Pittsburgh H6 Baltimore K3 Trenton Amboy D&amp;R].each do |str|
          expect(with_loc_names).to include(str)
        end
      end

      multiple_games = render(app_route: '/tiles/1889+18Chesapeake/all')
      expect(multiple_games).to include('Kouchi')
      expect(multiple_games).to include('Delmarva')

      %w[1889 18Chesapeake].each do |title|
        rendered = render(app_route: "/tiles/#{title}/all")

        expect(rendered).to include("#{title} Map Hexes")
        expect(rendered).to include("#{title} Tile Manifest")
        expect(rendered).not_to include('TODO')
      end

      expect(render(titles: ['18OE'], app_route: '/tiles/18OE/all')).to include('18OE Tile Manifest')
    end

    it 'keeps the 1856 CPR destination marker clear of Toronto revenue' do
      script = <<~RUBY
        require_tree 'engine/game/g_1856'

        %w[original 120 122 124].map do |name|
          game = Engine::Game::G1856::Game.new(Array.new(4) { |i| "P\#{i}" }, id: 1, seed: 1)
          hex = game.hex_by_id('N11')
          unless name == 'original'
            tile = game.tiles.find { |t| t.name == name }
            tile.rotate!(1)
            hex.lay(tile)
          end
          View::Game::Hex.html(hex: hex, game: game, role: :tile_page)
        end
      RUBY
      original, green, brown, gray = subject.context(['1856']).eval(Opal.compile(script))
      icon_position = %r{translate\(-16 -16\)"><g transform="translate\(([^)]+)\)"><image href="/icons/\.\./logos/1856/CPR\.svg"}

      expect(original[icon_position, 1]).to eq('-35 -60.62')
      expect(green[icon_position, 1]).to eq('35 60.62')
      expect(brown[icon_position, 1]).to eq('-35 -60.62')
      expect(gray[icon_position, 1]).to eq('-35 -60.62')
    end

    it 'renders a hex token with the simple logo when simple logos are enabled' do
      script = <<~RUBY
        # backtick_javascript: true
        require_tree 'engine/game/g_18_usa'
        `localStorage._data = {}`
        `localStorage.getItem = function(key) { return localStorage._data[key] || null }`
        `localStorage.setItem = function(key, value) { localStorage._data[key] = value }`
        game = Engine::Game::G18USA::Game.new(%w[Alice Bob], id: 1, seed: 1)
        corp = Engine::Corporation.new(sym: 'MP', name: 'Missouri Pacific', logo: '18_usa/MP',
                                       simple_logo: '18_usa/MP.alt', tokens: [0], type: :normal)
        hex = Engine::Hex.new('A27', layout: :flat, tile: Engine::Tile.from_code('X', :red, 'offboard=revenue:10'))
        hex.x = 0
        hex.y = 0
        hex.place_token(Engine::Token.new(corp))
        [false, true].map do |simple_logos|
          Lib::Storage['simple_logos_18USA'] = simple_logos
          View::Game::Hex.html(hex: hex, game: game, role: :tile_page)
        end
      RUBY
      full_logo, simple_logo = subject.context(['18USA']).eval(Opal.compile(script))

      expect(full_logo).to include('href="/logos/18_usa/MP.svg"')
      expect(simple_logo).to include('href="/logos/18_usa/MP.alt.svg"')
    end

    it 'keeps Montréal location names and upgrade costs clear on 1822CA tiles' do
      script = <<~RUBY
        require_tree 'engine/game/g_1822'
        require_tree 'engine/game/g_1822_ca'
        game = Engine::Game::G1822CA::Game.new(%w[P1 P2 P3 P4], id: 1, seed: 1)
        preprinted = game.hex_by_id('AF12')
        preprinted.x = 0
        preprinted.y = 0
        [[nil, 0], ['M1', 0], ['M1', 5], ['M2', 0], ['M2', 5], ['M4', 0], ['M4', 5]].map do |name, rotation|
          if name
            tile = game.tiles.find { |t| t.name == name }
            tile.rotate!(rotation)
            hex = Engine::Hex.new('AF12', layout: :flat, location_name: 'Montréal', tile: tile)
            hex.x = 0
            hex.y = 0
          else
            hex = preprinted
          end
          View::Game::Hex.html(hex: hex, game: game, role: :tile_page)
        end
      RUBY
      preprinted, *tiles = subject.context(['1822CA']).eval(Opal.compile(script))

      expect(preprinted).to include('<g transform="translate(-47.63 -27.5)"><text class="number" fill="black">$20</text>')

      {
        'M1' => '$40',
        'M2' => '$60',
        'M4' => '$80',
      }.each_with_index do |(_, cost), index|
        rotation0 = tiles[index * 2]
        rotation5 = tiles[(index * 2) + 1]

        expect(rotation0).to include('<g class="tile__text" transform="scale(1.1) translate(0 0)"')
        expect(rotation0).to include(%(<g transform="translate(47.63 -27.5)"><text class="number" fill="black">#{cost}</text>))
        expect(rotation5).to include('<g class="tile__text" transform="scale(1.1) translate(0 -61)"')
        expect(rotation5).to include(%(<g transform="translate(0 0)"><text class="number" fill="black">#{cost}</text>))
      end
    end

    it 'renders both C9 terrain costs separately on the 1868 Wyoming map' do
      script = <<~RUBY
        require_tree 'engine/game/g_1868_wy'
        game = Engine::Game::G1868WY::Game.new(%w[Alice Bob Carl Dana], id: 1, seed: 1)
        View::Game::Hex.html(hex: game.hex_by_id('C9'), game: game, role: :tile_page)
      RUBY
      html = subject.context(['1868 Wyoming']).eval(Opal.compile(script))

      expect(html.scan('class="number"').size).to eq(2)
      expect(html).to include('translate(55 0)', 'translate(27.5 -47.63)')
      expect(html.scan('/icons/cow_skull.svg').size).to eq(1)
      expect(html.scan('class="tile__water"').size).to eq(1)
      expect(html).to include('>C</text>', 'Cody')
    end

    it 'places the 18ESP future label at the fixed white position and normal laid position' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_esp'
        game = Engine::Game::G18ESP::Game.new(%w[Alice Bob Carol], id: 1, seed: 1)
        hexes = %w[D6 J20 C31].map { |coord| View::Game::Hex.html(hex: game.hex_by_id(coord), game: game, role: :tile_page) }
        hex = game.hex_by_id('D6')
        tile = game.tile_by_id('L132-0').dup
        tile.rotate!(2)
        hex.lay(tile)
        hexes << View::Game::Hex.html(hex: hex, game: game, role: :tile_page)
        hexes
      RUBY
      htmls = subject.context(['18ESP']).eval(Opal.compile(script))

      htmls.first(3).each do |html|
        expect(html).to include('translate(-13 -13)"><g transform="translate(-44 31)">')
      end
      expect(htmls.last).to include('translate(-13 -13)"><g transform="translate(60 0)">')
    end

    it 'keeps the 18ESP L96 mine symbol clear of the revenue circle' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_esp'
        game = Engine::Game::G18ESP::Game.new(%w[Alice Bob Carol], id: 1, seed: 1)
        tile = game.tile_by_id('L96-0').dup
        hex = Engine::Hex.new('A1', layout: :flat, tile: tile)
        View::Game::Hex.html(hex: hex, game: game, role: :tile_page)
      RUBY
      html = subject.context(['18ESP']).eval(Opal.compile(script))

      expect(html).to include(
        '<g transform="translate(20.09 11.6)"><g transform="rotate(390)">'\
        '<g transform="translate(38 0) rotate(0)"><text class="tile__text" transform="scale(1.5), rotate(-390)">⚒'
      )
    end

    it 'renders the 18OE map and market with a supported player count' do
      expect(render(titles: ['18OE'], app_route: '/map/18OE')).not_to include('Loading game: 18OE')
      expect(render(titles: ['18OE'], app_route: '/market/18OE')).not_to include('Loading game: 18OE')
    end

    it 'shows 18OE paired par cards and keeps regional logos off the stock market grid' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'

        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        player = game.players.first
        game.bank.spend(5000, player)
        regional = game.corporation_by_id('LNWR')
        game.par_corporation(regional, game.stock_market.par_prices.find { |sp| sp.price == 60 })
        game.share_pool.buy_shares(player, regional.shares.first)
        game.place_home_token(regional)
        game.minor_regional_order << regional
        major = game.corporation_by_id('GWR')
        game.bank.spend(5000, player)
        game.par_corporation(major, game.stock_market.par_prices.find { |sp| sp.price == 75 })
        game.share_pool.buy_shares(player, major.shares.first)
        game.place_home_token(major)
        game.minor_regional_order << major
        Engine::Game::G18OE::Step::BuySellParShares.new(game, []).float_major(major)

        html = View::Game::StockMarket.html(game: game, explain_colors: true)
        par_html = html[/id="par_prices".*/m] || ''
        [html, par_html, html.scan('/logos/18_oe/LNWR.svg').size, html.scan('/logos/18_oe/GWR.svg').size]
      RUBY
      html, par_html, lnwr_logos, gwr_logos = subject.context(['18OE']).eval(Opal.compile(script))

      expect(html).to include('Par Prices', 'Regional par values', 'Major par values')
      expect(par_html).to include('>60</span>', '>100</span>', 'title="LNWR"', 'title="GWR"', 'left: 2px')
      expect(par_html.scan('/logos/18_oe/LNWR.svg').size).to eq(1)
      expect(par_html.scan('/logos/18_oe/GWR.svg').size).to eq(1)
      expect(lnwr_logos).to eq(1)
      expect(gwr_logos).to eq(2)
    end

    it 'keeps the par chart, without par cards, on 1837 and 1880' do
      %w[1837 1880].each do |title|
        expect(render(titles: [title], app_route: "/market/#{title}")).not_to include('Loading game', 'Par Prices')
      end
    end

    it 'keeps par cards fixed size and overlaps crowded logos evenly' do
      script = <<~RUBY
        require_tree 'engine/game/g_1830'

        game = Engine::Game::G1830::Game.new(%w[Alice Bob Carl Dana], id: 1, seed: 1)
        price = game.stock_market.par_prices.find { |sp| sp.price == 67 }
        corporations = game.corporations
        corporations.first(4).each do |corp|
          game.par_corporation(corp, price)
          corp.ipoed = true
        end
        html4 = View::Game::StockMarket.html(game: game, explain_colors: true)
        corporations.drop(4).each do |corp|
          game.par_corporation(corp, price)
          corp.ipoed = true
        end
        html8 = View::Game::StockMarket.html(game: game, explain_colors: true)
        [html4, html8]
      RUBY
      html4, html8 = assets_for(['1830']).context(['1830']).eval(Opal.compile(script))

      par4 = html4[/id="par_prices".*/m] || ''
      expect(par4).to include('width: 150px; height: 48px; box-sizing: border-box')
      expect(par4.scan(/left: ([\d.]+)px/).flatten.map(&:to_f)).to eq([2.0, 30.0, 58.0, 86.0])

      par8 = html8[/id="par_prices".*/m] || ''
      expect(par8.scan(/left: ([\d.]+)px/).flatten.map(&:to_f)).to eq([2.0, 14.0, 26.0, 38.0, 50.0, 62.0, 74.0, 86.0])
    end

    it 'renders the 18OE Russia-Austria-Hungary-Italy map with the Russia-Austria-Hungary title it builds on' do
      title = '18OE Russia-Austria-Hungary-Italy Scenario'
      expect(render(titles: [title], app_route: '/map/18OE%20Russia-Austria-Hungary-Italy%20Scenario')).to include('München')
    end

    it 'fades out-of-play land and hides out-of-play port and ferry graphics on the 18OE scenario map' do
      title = '18OE Russia-Austria-Hungary-Italy Scenario'
      html = render(titles: [title], app_route: '/map/18OE%20Russia-Austria-Hungary-Italy%20Scenario')

      expect(html.scan('fill="#e0e0e0"').size).to eq(366)
      expect(html.scan('grayscale(1)').size).to eq(366)
      expect(html).to include('London')

      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'
        game = Engine::Game::G18OERUAHIT::Game.new({ 1 => 'Player 1', 2 => 'Player 2' }, id: 1, seed: 1)
        game.map_faded_hexes
        hidden_hex = View::Game::Hex.html(hex: game.hex_by_id('AB21'), game: game, clickable: false)
        visible_hex = View::Game::Hex.html(hex: game.hex_by_id('AG46'), game: game, clickable: false)
        faded_hex = game.map_faded_hexes.find { |hex| hex.id == 'M28' }
        faded = View::Game::Hex.html(hex: faded_hex, faded: true, game: game)
        [hidden_hex, visible_hex, faded]
      RUBY
      hidden_html, visible_html, faded_html = subject.context([title]).eval(Opal.compile(script))

      expect(hidden_html).not_to include('private_port', Engine::Game::G18OE::Map::FERRY_TRACK_COLOR)
      expect(visible_html).to include('ferry_1', Engine::Game::G18OE::Map::FERRY_TRACK_COLOR)
      expect(faded_html).to include('fill="#e0e0e0"', 'grayscale(1)', 'London')
      expect(faded_html).not_to include('offshore_docks')
    end

    it 'renders login' do
      expect(render(app_route: '/login')).to include('Login')
    end

    it 'renders the captcha on the login form of a game card page' do
      html = render(
        app_route: '/game/1',
        turnstile_sitekey: 'site-key',
        game_data: { id: 1, status: 'new', title: '1889', players: [], actions: [] },
      )

      expect(html).to include('You need to login before joining a game:')
      expect(html).to include('class="turnstile"')
    end

    it 'renders signup' do
      expect(render(app_route: '/signup')).to include('Signup')
    end

    context '/map' do
      {
        # games with config but not full implementation; just do a quick spot check
        '1817' => %w[Pittsburgh],
        '1817NA' => %w[
          Anchorage The Klondike Dawson City Hazelton Arctic Edmonton Winnipeg
          Quebec Europe Seattle Denver Toronto New York Hawaii Los Angeles
          Guadalajara Mexico City Miami New Orleans Belize South America
          20 30 40 50 60 80 15 10 B Asia
        ],
        '1846' => %w[Chicago],

        # games with full implementation; verify every string on the map
        '1889' => %w[
          1 10 11 12 13 14 2 20 3 30 4 40 5 6 60 7 8 80 9 A AR Anan Awaji B C D
          D100 D80 E ER F G H I IR Ikeda Imabari J K KO Komatsujima Kotohira
          Kouchi Kouen KU Kubokawa L Marugame Matsuyama Muki Muroto Nahari
          Nakamura Nangoku Naruto Niihama Ohzu Okayama Ritsurin SR Saijou
          Sakaide Sukumo T TR Takamatsu Tokushima UR Uwajima Yawatahama
        ],
        '18Chesapeake' => %w[
          1 10 100 11 12 13 14 2 3 30 4 40 5 50 6 60 7 8 80 9 A Allentown Amboy
          B B&amp;O B&amp;S Baltimore Berlin Burlington C C&amp;A C&amp;O
          C&amp;OC C-P Camden Charleroi Charlottesville Coal Columbia
          Connellsville D D&amp;R DC Delmarva E Easton F Fredericksburg G Green
          H Hagerstown Harrisburg I J K L LV Leesburg Lynchburg N&amp;W New
          Norfolk OO Ohio PLE PRR Peninsula Philadelphia Pittsburgh Princeton
          Richmond SRR Spring Strasburg Trenton Virginia Washington West
          Wilmington York
        ],
      }.each do |game_title, expected_strings|
        context game_title do
          it 'renders map' do
            rendered = render(titles: [game_title], app_route: "/map/#{game_title}")

            aggregate_failures 'expected strings' do
              expected_strings.each { |s| expect(rendered).to include(s) }
            end
          end
        end
      end
    end

    ['1822PNW SRS', '1822PNW Short Scenario', '1880 Romania'].each do |title|
      it "loads the parent of #{title} before the title itself" do
        expect(render(titles: [title], app_route: "/map/#{title}")).to include("<h2>#{title}</h2>")
      end
    end

    it 'renders new_game' do
      expect(render(app_route: '/new_game')).to include('Create New Game')
      expect(render(app_route: '/new_game', title: '1889')).to include('Shikoku 1889')
    end

    it 'renders Aggressive Game on the 18OE setup form' do
      html = render(app_route: '/new_game', title: '18OE')

      expect(html).to include('Designs In Creative Entertainment, LLC.', 'Aggressive Game')
      expect(render(app_route: '/new_game', title: '18OE UK-France Scenario')).not_to include('Aggressive Game')
    end

    it 'offers Extended Full Game for an eight-player 18OE hotseat game' do
      script = <<~RUBY
        standard = View::CreateGame.html(title: '18OE')
        hotseat = { title: '18OE', mode: :hotseat, min_players: 2, max_players: 8 }
        extended = View::CreateGame.html(**hotseat, optional_rules: [:extended_full_game])
        without_rule = View::CreateGame.html(**hotseat)
        two_players = View::CreateGame.html(**hotseat.merge(max_players: 2))
        scenario = View::CreateGame.html(title: '18OE UK-France Scenario')
        [standard, extended, without_rule, two_players, scenario]
      RUBY
      standard, extended, without_rule, two_players, scenario = subject.context([]).eval(Opal.compile(script))

      expect(standard).to include('Extended Full Game')
      expect(extended).to include('Player 8', 'Extended Full Game')
      expect(extended).to match(%r{<button[^>]*disabled="false"[^>]*>Create</button>})
      expect(without_rule).to match(%r{<button[^>]*disabled="true"[^>]*>Create</button>})
      expect(two_players).to match(/<input[^>]*id="extended_full_game"[^>]*disabled="true"/)
      expect(scenario).not_to include('Extended Full Game')
    end

    it 'opens with default player counts and the optional rules they allow' do
      script = <<~RUBY
        `globalThis.window = { history: { replaceState() {} }, scroll() {}, requestAnimationFrame() {} }`
        form = View::CreateGame.new(nil, {})
        form.define_singleton_method(:store_app_route) {}
        form.html
        form.select_game(Engine.meta_by_title('1888'))
        g1888 = form.html
        form.instance_variable_get(:@inputs)[:max_players] = `{ elm: { value: '6' } }`
        form.select_game(Engine.meta_by_title('18OE'))
        [View::CreateGame.html(title: '18OE', mode: :hotseat), g1888, form.html]
      RUBY
      first, g1888, later = subject.context([]).eval(Opal.compile(script))

      expect(first).to match(/<input[^>]*id="medium_start"[^>]*disabled="false"/)
      expect(first).to match(%r{<button[^>]*disabled="false"[^>]*>Create</button>})
      expect(g1888).to match(/<input[^>]*id="north"[^>]*checked="true"[^>]*disabled="false"/)
      expect(later).to include('Max Players (7)')
      expect(later).to match(/<input[^>]*id="max_players"[^>]*value="7"/)
    end

    it 'creates a hotseat game with fewer players than the hidden minimum' do
      script = <<~RUBY
        `globalThis.window = { history: { replaceState() {} }, scroll() {}, requestAnimationFrame() {} }`
        form = View::CreateGame.new(nil, { mode: :hotseat, title: '1825' })
        form.html
        created = nil
        form.define_singleton_method(:params) do
          { title: '1825', min_players: '4', max_players: '3', player_1: 'A', player_2: 'B', player_3: 'C' }
        end
        form.define_singleton_method(:create_hotseat) { |**opts| created = opts }
        form.define_singleton_method(:store) { |*| }
        form.submit
        created ? [created[:title], created[:min_players], created[:players].size].join('|') : 'refused'
      RUBY
      result = subject.context([]).eval(Opal.compile(script))

      expect(result).to eq('1825|3|3')
    end

    it 'shows game variants as cards with the standard game first' do
      script = <<~RUBY
        [
          View::CreateGame.html(title: '18OE'),
          View::CreateGame.html(title: '18OE UK-France Scenario'),
          View::CreateGame.html(title: '18NY'),
          View::CreateGame.html(title: '1889'),
        ]
      RUBY
      full_game, scenario, g18ny, g1889 = subject.context([]).eval(Opal.compile(script))
      selected_card = ->(name) { /<div class="variant-card selected"[^>]*><div class="variant-card-name">#{name}</ }

      expect(full_game).to include('Game Variants', 'Optional Rules', 'Short Scenarios', 'Medium Scenarios',
                                   'Full Game<span class="variant-badge">Standard</span>',
                                   'France-Prussia</div><div class="variant-card-details">2-3 players')
      expect(full_game).not_to include('Game Variants / Optional Rules', 'Prealpha ·')
      expect(full_game.index('Full Game')).to be < full_game.index('Short Scenarios')
      expect(full_game.index('Short Scenarios')).to be < full_game.index('Medium Scenarios')
      expect(full_game.index('Medium Scenarios')).to be < full_game.index('Optional Rules')
      expect(full_game).to match(selected_card['Full Game'])
      expect(full_game.scan('variant-card selected').size).to eq(1)

      expect(scenario).to match(selected_card['UK-France'])
      expect(scenario.scan('variant-card selected').size).to eq(1)
      expect(scenario).to include('Concessions')

      expect(g18ny).to match(selected_card['18NY<span class="variant-badge">Standard</span>'])
      expect(g18ny).to include('1st Edition rules · 2-6 players')

      expect(g1889).to include('Optional Rules')
      expect(g1889).not_to include('Game Variants', 'variant-card')
    end

    it 'renders game' do
      needs = {
        game_data: {
          id: 1,
          user: { id: 1, name: 'Player 1' },
          players: [{ id: 1, name: 'Player 1' }, { id: 2, name: 'Player 2' }],
          title: '1889',
          actions: [],
          loaded: true,
        },
        user: {
          id: 1,
          name: 'Player 1',
          settings: { consent: true },
        },
      }

      expect(render(app_route: '/game/1', **needs)).to include('Takamatsu E-Railroad', '/game/next?from=1')
      expect(render(app_route: '/game/1', **needs, user: nil)).not_to include('/game/next')
      expect(render(app_route: '/game/1#entities', **needs)).to include('entities', 'Player 1', 'Awa Railroad')
      expect(render(app_route: '/game/1#map', **needs)).to include('Kotohira')
      expect(render(app_route: '/game/1#market', **needs)).to include('The Bank', 'Cash', 'Par value')
      expect(render(app_route: '/game/1#info', **needs)).to include('Trains', 'Game Phases', 'Shikoku 1889')
      expect(render(app_route: '/game/1#tiles', **needs)).to include('492')
      expect(render(app_route: '/game/1#spreadsheet', **needs)).to include('Value')
      expect(render(app_route: '/game/1#tools', **needs)).to include('Clone Game')
      expect(render(app_route: '/game/1#auto', **needs)).to include('Auto Actions')
    end

    it 'shows each player their own certificate limit in the spreadsheet' do
      fixture = JSON.parse(File.read('public/fixtures/1835/swap_to.json'))
      data = fixture.merge('actions' => fixture['actions'].take_while { |action| action['id'] <= 678 })
      html = render(titles: [fixture['title']], app_route: '/game/1#spreadsheet',
                    game_data: data, user: { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } })

      certs_row = html[%r{<tr[^>]*><th class="left">Certs.*?</tr>}]
      expect(certs_row).to include('>Certs<', '14/20', '20/21', '16/20')
      expect(certs_row).not_to include('Certs/19', 'color: red')
    end

    it 'shows remaining track rights and removed regionals in the first 18OE stock round' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'
        require_tree 'engine/game/g_18_oe_uk_fr'

        def start_stock_round(game)
          game.instance_variable_set(:@round, game.stock_round)
        end

        players = { 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }
        game = Engine::Game::G18OE::Game.new(players, id: 1, seed: 1)
        start_stock_round(game)
        initial = View::Game::Help.html(game: game)
        game.claim_region!(game.corporation_by_id('A'), 'UK')
        after_claim = View::Game::Help.html(game: game)
        %w[B C D].zip(%w[UK FR PHS]).each { |id, zone| game.claim_region!(game.corporation_by_id(id), zone) }
        after_withdrawal = View::Game::Help.html(game: game)

        scenario = Engine::Game::G18OEUKFR::Game.new(players, id: 1, seed: 1)
        start_stock_round(scenario)
        short_initial = View::Game::Help.html(game: scenario)
        scenario.remove_regional!(scenario.corporation_by_id('LNWR'))
        %w[C H K M].zip(%w[UK UK FR FR]).each { |id, zone| scenario.claim_region!(scenario.corporation_by_id(id), zone) }
        short_after_removal = View::Game::Help.html(game: scenario)

        scenario.instance_variable_set(:@turn, 2)
        start_stock_round(scenario)
        [initial, after_claim, after_withdrawal, short_initial, short_after_removal, View::Game::Help.html(game: scenario)]
      RUBY
      initial, after_claim, after_withdrawal, short_initial, short_after_removal, second_round =
        subject.context(['18OE', '18OE UK-France Scenario']).eval(Opal.compile(script))

      expect(initial).to include('Track rights zones:', 'United Kingdom (UK): 2 left',
                                 'Prussia, Holland, Switzerland (PHS)', 'France, Belgium (FR)',
                                 'Austria-Hungary (AH)', 'Italy (IT)', 'Spain, Portugal (SP)',
                                 'Sweden, Norway, Denmark (SC)', 'Russia (RU)')
      expect(initial).not_to include('Home station placement', 'Removed regionals')
      expect(after_claim).to include('United Kingdom (UK): 1 left', 'Prussia, Holland, Switzerland (PHS): 2 left')
      expect(after_withdrawal).to include('United Kingdom (UK): 0 left', 'Prussia, Holland, Switzerland (PHS): 0 left',
                                          'France, Belgium (FR): 0 left', 'Austria-Hungary (AH): 2 left')
      expect(short_initial).to include('United Kingdom (UK): 2 left', 'France, Belgium (FR): 2 left')
      expect(short_initial).not_to include('Austria-Hungary (AH)', 'Prussia, Holland, Switzerland (PHS)')
      expect(short_after_removal).to include('United Kingdom (UK): 0 left', 'France, Belgium (FR): 0 left',
                                             'Removed regionals: London and North Western Railway.')
      expect(second_round).not_to include('Track rights zones:', 'Removed regionals')
    end

    it 'renders the track-rights information table below the 18OE map' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'

        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        game.instance_variable_set(:@round, game.stock_round)
        round = game.round
        player = round.current_entity
        minor = game.corporation_by_id('A')
        company = game.company_by_id('A')
        company.owner = player
        player.companies << company
        game.bank.spend(120, minor)
        price = round.active_step.get_par_prices(player, minor).first
        game.process_action(Engine::Action::Par.new(player, corporation: minor, share_price: price))
        step = game.round.active_step
        raise 'Expected minor home token prompt' unless step.is_a?(Engine::Game::G18OE::Step::HomeToken)

        user = { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => game.raw_actions, 'loaded' => true,
                 'status' => 'active', 'user' => user,
                 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1')
      RUBY
      html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(html).to include('Track Rights Zone', 'Home Token', 'Available',
                              'United Kingdom (UK)', 'Prussia, Holland, Switzerland (PHS)',
                              'France, Belgium (FR)')
      expect(html).not_to include('Select a track rights zone for', 'cannot be continued')
    end

    it 'renders an 18OE stock round with a floated minor and a regional without error' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'

        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        game.instance_variable_set(:@turn, 2)
        game.instance_variable_set(:@round, game.stock_round)
        round = game.round
        player = round.current_entity
        minor = game.corporation_by_id('K')
        game.share_pool.buy_shares(player, minor.shares.first.to_bundle, exchange: :free)
        game.bank.spend(120, minor)
        game.claim_region!(minor, 'UK')
        game.minor_regional_order << minor
        regional = game.corporation_by_id('LNWR')
        game.bank.spend(2000, player)
        par_price = round.active_step.get_par_prices(player, regional).find { |price| price.price == 60 }
        game.par_corporation(regional, par_price)
        game.share_pool.buy_shares(player, regional.shares.first)
        game.place_home_token(regional)
        game.minor_regional_order << regional
        round.send(:clear_cache!)
        user = { 'id' => player.id, 'name' => player.name, 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => [], 'loaded' => true,
                 'status' => 'active', 'user' => user,
                 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1')
      RUBY
      html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(html).to include('Stock Round')
      expect(html).not_to include('cannot be continued')
    end

    it 'swaps the 18OE map legend to limited assets after the major phase starts' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'

        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        game.instance_variable_set(:@round, game.stock_round)
        round = game.round
        player = round.current_entity
        minor = game.corporation_by_id('A')
        company = game.company_by_id('A')
        company.owner = player
        player.companies << company
        game.bank.spend(120, minor)
        price = round.active_step.get_par_prices(player, minor).first
        game.process_action(Engine::Action::Par.new(player, corporation: minor, share_price: price))
        game.define_singleton_method(:major_phase?) { true }
        user = { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => game.raw_actions, 'loaded' => true,
                 'status' => 'active', 'user' => user,
                 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1')
      RUBY
      html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(html).to include('Limited Asset', 'Remaining', 'North Sea port authority',
                              'Mediterranean port authority', 'Pullmans')
      expect(html).not_to include('Track Rights Zone', 'cannot be continued')
    end

    it 'renders Minor E track controls with only the blue-terrain point remaining' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'
        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        entity = game.corporation_by_id('E')
        entity.owner = game.players.first
        game.bank.spend(120, entity)
        game.minor_floated_regions['E'] = 'UK'
        city = game.hex_by_id('J27').tile.cities.first
        city.remove_all_reservations!
        city.place_token(entity, entity.tokens.first, free: true)
        round = Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::Track], round_num: 1)
        round.entities = [entity]
        round.instance_variable_set(:@current_operator, entity)
        game.instance_variable_set(:@round, round)
        step = round.steps.last
        step.instance_variable_get(:@round).tile_points_used = 3
        hex = game.hex_by_id('J29')
        hex.lay(Engine::Tile.from_code('J29', :white, 'double_town=revenue:0;upgrade=cost:45,terrain:river'))
        game.graph.clear
        raise 'Eligible zero-point hex should keep Track active' unless step.auto_actions(entity).nil?
        tile = step.upgradeable_tiles(entity, hex).first
        selector = Lib::TileSelector.new(hex, tile, [0, 0], nil, entity, :map)
        user = { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => [], 'loaded' => true,
                 'status' => 'active', 'user' => user, 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        html = View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1', tile_selector: selector)
        hex.lay(Engine::Tile.from_code('J29', :white, 'double_town=revenue:0'))
        game.graph.clear
        auto_actions = step.auto_actions(entity)
        unless auto_actions&.map { |action| [action.type, action.entity] } == [['pass', entity]]
          raise 'Expected one automatic Pass for E when no zero-point candidate remains'
        end
        html
      RUBY
      html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(html).to include('Lay Track', 'Used 3/3 track points + 1 blue-terrain point (yellow lays only)',
                              'Yellow 1', 'Upgrade 2', 'Metropolis yellow 2', 'Metropolis upgrade 4',
                              'Skip (Track)', '✔', '✖')
      expect(html).not_to include('cannot be continued')
    end

    it 'renders Minor F track controls and independent E/F points on an acquiring major' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'
        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        entity = game.corporation_by_id('F')
        entity.owner = game.players.first
        game.bank.spend(120, entity)
        game.minor_floated_regions['F'] = 'UK'
        city = game.hex_by_id('J27').tile.cities.first
        city.remove_all_reservations!
        city.place_token(entity, entity.tokens.first, free: true)
        round = Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::Track], round_num: 1)
        round.entities = [entity]
        round.instance_variable_set(:@current_operator, entity)
        game.instance_variable_set(:@round, round)
        step = round.steps.last
        step.instance_variable_get(:@round).tile_points_used = 3
        hex = game.hex_by_id('J29')
        hex.lay(Engine::Tile.from_code('J29', :white, 'double_town=revenue:0;upgrade=cost:45,terrain:mountain'))
        game.graph.clear
        raise 'Eligible green zero-point hex should keep Track active' unless step.auto_actions(entity).nil?
        tile = step.upgradeable_tiles(entity, hex).first
        selector = Lib::TileSelector.new(hex, tile, [0, 0], nil, entity, :map)
        user = { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => [], 'loaded' => true,
                 'status' => 'active', 'user' => user, 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        minor_html = View::GamePage.html(game: game, game_data: data, user: user,
                                        app_route: '/game/1', tile_selector: selector)
        major = game.corporation_by_id('LNWR')
        major.type = :major
        major.owner = game.players.first
        game.add_minor_charter!(game.corporation_by_id('E'), major)
        game.add_minor_charter!(entity, major)
        city.remove_tokens!
        city.place_token(major, major.tokens.first, free: true)
        game.graph.clear
        round = Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::Track], round_num: 1)
        round.entities = [major]
        round.instance_variable_set(:@current_operator, major)
        game.instance_variable_set(:@round, round)
        round.tile_points_used = 6
        major_html = View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1')
        [minor_html, major_html]
      RUBY
      minor_html, major_html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(minor_html).to include('Lay Track', 'Used 3/3 track points + 1 green-terrain point (yellow lays only)',
                                    'Yellow 1', 'Upgrade 2', 'Metropolis yellow 2', 'Metropolis upgrade 4',
                                    'Skip (Track)', '✔', '✖')
      expect(major_html).to include('Used 6/6 track points + 1 blue-terrain point + 1 green-terrain point (yellow lays only)',
                                    'Skip (Track)')
      expect(minor_html + major_html).not_to include('cannot be continued')
    end

    it 'shows 18OE track point costs for an ordinary railroad and Minor B\'s owner' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'

        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        major = game.corporation_by_id('LNWR')
        major.type = :major
        major.owner = game.players.first
        major.tokens.first.city = game.hex_by_id('J27').tile.cities.first
        round = Engine::Round::Operating.new(game, [Engine::Game::G18OE::Step::Track], round_num: 1)
        round.entities = [major]
        round.instance_variable_set(:@current_operator, major)
        game.instance_variable_set(:@round, round)
        ordinary = View::Game::Help.html(game: game)
        game.add_minor_charter!(game.corporation_by_id('B'), major)
        with_b = View::Game::Help.html(game: game)
        [ordinary, with_b]
      RUBY
      ordinary, with_b = subject.context(['18OE']).eval(Opal.compile(script))

      expect(ordinary).to include('Used 0/6 track points', 'Yellow 1', 'Upgrade 2',
                                  'Metropolis yellow 2', 'Metropolis upgrade 4')
      expect(ordinary).not_to include('Upgrade without cities')
      expect(with_b).to include('Used 0/6 track points', 'Upgrade without cities 1')
    end

    it 'renders the 18OE Minor D bonus tokens on the map' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'
        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        game.minor_d_private.owner = game.corporation_by_id('D')
        hex = game.hex_by_id('N31')
        user = { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => [], 'loaded' => true,
                 'status' => 'active', 'user' => user, 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        game.place_minor_d_token!(hex)
        early_html = View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1#map')
        game.event_minor_d_token!
        game.place_minor_d_token!(hex)
        late_html = View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1#map')
        [early_html, late_html]
      RUBY
      early_html, late_html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(early_html).to include('href="/icons/18_oe/plus_twenty.svg"')
      expect(late_html).to include('href="/icons/18_oe/plus_forty.svg"')
      expect(late_html).not_to include('href="/icons/18_oe/plus_twenty.svg"')
    end

    it 'shows 18OE privates with rare actions after the corporations in a stock round' do
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'

        game = Engine::Game::G18OE::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1, seed: 1)
        game.instance_variable_set(:@round, game.stock_round)
        player = game.round.current_entity
        company = game.company_by_id('RSC')
        company.owner = player
        player.companies << company
        user = { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } }
        data = { 'id' => 1, 'title' => '18OE', 'actions' => [], 'loaded' => true,
                 'status' => 'active', 'user' => user,
                 'players' => game.players.map { |p| { 'id' => p.id, 'name' => p.name } } }
        View::GamePage.html(game: game, game_data: data, user: user, app_route: '/game/1')
      RUBY
      html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(html).to include('Robert Stephenson and Company', 'Flip face down', 'Remove from game')
      expect(html.index('Robert Stephenson and Company')).to be > html.rindex('corp card')
      expect(html.index('Robert Stephenson and Company')).to be < html.index('class="players"')
    end

    it 'renders the action log after a saved skip from a converted 18OE fixture' do
      fixture = JSON.parse(File.read('public/fixtures/18OEUKSpainScenario/uk_spain_3p.json'))
      action = fixture['actions'].find { |a| (a['auto_actions'] || []).any? { |auto| auto['type'] == 'skip' } }
      data = fixture.merge('actions' => fixture['actions'].take_while { |a| a['id'] <= action['id'] })
      html = render(titles: [fixture['title']], app_route: '/game/1',
                    game_data: data, user: { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } })

      expect(action['auto_actions'].map { |auto| auto['type'] }).to include('skip')
      expect(html).to include('History', 'D lays tile #8 with rotation 3 on W12', 'D skips place a token',
                              'D skips run routes', 'D does not run')
      expect(html).not_to include('cannot be continued')
    end

    describe 'Frost 1831' do
      def frost_game_until_float
        game = Engine::Game::GFrost1831::Game.new({ 1 => 'Player 1', 2 => 'Player 2', 3 => 'Player 3' }, id: 1)
        100.times do
          break unless game.round.is_a?(Engine::Round::Auction)

          entity = game.current_entity
          step = game.round.active_step
          auctioning = step.auctioning
          company = step.available.find(&:company?)
          game.process_action(
            if auctioning.is_a?(Engine::Corporation)
              Engine::Action::Par.new(entity, corporation: auctioning,
                                              share_price: step.get_par_prices(entity, auctioning).first)
            elsif !auctioning && company
              Engine::Action::Bid.new(entity, company: company, price: company.value)
            else
              Engine::Action::Pass.new(entity)
            end
          )
        end
        corporation = game.corporation_by_id('CM')
        player = game.current_entity
        game.process_action(Engine::Action::Par.new(player, corporation: corporation,
                                                            share_price: game.stock_market.par_prices.first))
        20.times do
          break if corporation.floated?

          entity = game.current_entity
          game.process_action(
            if entity == player
              Engine::Action::BuyShares.new(entity, shares: corporation.ipo_shares.first, percent: 10)
            else
              Engine::Action::Pass.new(entity)
            end
          )
        end
        game
      end

      it 'renders the Influence Arena below the Faction choice' do
        game = frost_game_until_float
        expect(game.round.active_step).to be_a(Engine::Game::GFrost1831::Step::ChooseFactions)

        player = game.current_entity
        needs = {
          game_data: {
            id: 1,
            user: { id: player.id, name: player.name },
            players: game.players.map { |p| { id: p.id, name: p.name } },
            title: 'Frost 1831',
            actions: game.actions.map(&:to_h),
            loaded: true,
          },
          user: { id: player.id, name: player.name, settings: { consent: true } },
        }

        expect(render(app_route: '/game/1', **needs)).to include('Choose faction to support for', 'Influence Arena')
      end

      it 'renders the Influence Arena below the Influence choice' do
        game = frost_game_until_float
        corporation = game.corporation_by_id('CM')
        2.times do
          game.process_action(Engine::Action::Choose.new(game.current_entity, choice: game.round.active_step.choices.keys.first))
        end
        50.times do
          break if game.round.active_step.is_a?(Engine::Game::GFrost1831::Step::ChooseInfluence)

          entity = game.current_entity
          step = game.round.active_step
          share = corporation.ipo_shares.first
          game.process_action(
            if share && step.actions(entity).include?('buy_shares') && step.can_buy?(entity, share.to_bundle)
              Engine::Action::BuyShares.new(entity, shares: share, percent: share.percent)
            else
              Engine::Action::Pass.new(entity)
            end
          )
        end
        expect(game.round.active_step).to be_a(Engine::Game::GFrost1831::Step::ChooseInfluence)

        player = corporation.owner
        needs = {
          game_data: {
            id: 1,
            user: { id: player.id, name: player.name },
            players: game.players.map { |p| { id: p.id, name: p.name } },
            title: 'Frost 1831',
            actions: game.actions.map(&:to_h),
            loaded: true,
          },
          user: { id: player.id, name: player.name, settings: { consent: true } },
        }

        expect(render(app_route: '/game/1', **needs)).to include('Allocate Influence for CM (Influence Zone)', 'Influence Arena')
      end

      def frost_bot_action(game, step, entity, actions, neutral: false)
        if actions.include?('choose')
          choice = (frost_neutral_choice(game, step) if neutral) || step.choices.keys.first
          choice = 'pass' if step.is_a?(Engine::Game::GFrost1831::Step::Vote) && step.choices.include?('pass')
          choice = game.intervention_choices.keys.first if step.is_a?(Engine::Game::GFrost1831::Step::Intervention)
          Engine::Action::Choose.new(entity, choice: choice)
        elsif actions.include?('place_token') && !step.is_a?(Engine::Game::GFrost1831::Step::FactionAction)
          hex = game.hexes.find { |h| step.available_hex(entity, h) }
          Engine::Action::PlaceToken.new(entity, city: hex.tile.cities.first, slot: 0)
        elsif actions.include?('buy_shares')
          (frost_neutral_buy(game, step, entity) if neutral) || frost_bot_buy(game, step, entity)
        elsif actions.include?('run_routes')
          Engine::Action::RunRoutes.new(entity, routes: [])
        elsif actions.include?('dividend')
          Engine::Action::Dividend.new(entity, kind: 'withhold')
        elsif actions.include?('buy_train') && frost_bot_train(game, step, entity)
          train = game.depot.min_depot_train
          Engine::Action::BuyTrain.new(entity, train: train, price: train.price)
        else
          Engine::Action::Pass.new(entity)
        end
      end

      def frost_neutral_distances
        movements = Engine::Game::GFrost1831::ParliamentMovement::MOVEMENTS
        distances = { '3,4' => 0 }
        until distances.size == movements.size
          movements.each do |from, destinations|
            reachable = destinations.filter_map { |d| distances[d] }.min
            distances[from] = reachable + 1 if reachable && !distances[from]
          end
        end
        distances
      end

      def frost_neutral_choice(game, step)
        row, col = game.government_marker
        step.choices.keys.min_by do |sym|
          destination = Engine::Game::GFrost1831::ParliamentMovement.move(row, col, sym)
          destination ? frost_neutral_distances[destination.join(',')] : 99
        end
      end

      def frost_neutral_buy(game, step, player)
        return Engine::Action::Pass.new(player) if game.government_neutral? && game.founded_factions.size > 1

        row, col = game.government_marker
        faction = game.factions.select { |f| step.can_buy?(player, f.ipo_shares.first&.to_bundle) }.min_by do |f|
          frost_neutral_distances[Engine::Game::GFrost1831::ParliamentMovement.move(row, col, f.id)&.join(',')] || 99
        end
        Engine::Action::BuyShares.new(player, shares: faction.ipo_shares.first, percent: 10) if faction
      end

      def frost_bot_buy(game, step, player)
        cm = game.corporation_by_id('CM')
        intervening = game.corporation_factions(cm).map { |f| game.corporation_by_id(game.opposite_faction(f)) }
        faction = intervening.find do |f|
          !f.floated? && game.players.none? { |p| p != player && p.percent_of(f).positive? } &&
            step.can_buy?(player, f.ipo_shares.first.to_bundle)
        end
        return Engine::Action::BuyShares.new(player, shares: faction.ipo_shares.first, percent: 10) if faction

        corporations = game.corporations.reject { |c| game.faction?(c) }
        unless corporations.any? { |c| c.owner == player }
          corporation = corporations.find { |c| game.can_par?(c, player) }
          price = game.stock_market.par_prices.find { |p| p.price == 100 }
          return Engine::Action::Par.new(player, corporation: corporation, share_price: price)
        end

        corporation = corporations.find { |c| c.owner == player && !c.floated? }
        share = corporation&.ipo_shares&.first
        return Engine::Action::Pass.new(player) if !share || !step.can_buy?(player, share.to_bundle)

        Engine::Action::BuyShares.new(player, shares: share, percent: 10)
      end

      def frost_bot_train(game, step, corporation)
        train = game.depot.min_depot_train
        wanted = train.name == '2' || (train.name == '3' && !game.parliament_open?)
        wanted &&= corporation.id != 'CM' || corporation.trains.empty?
        wanted && corporation.cash >= train.price && step.room?(corporation)
      end

      def frost_play_until(game, step_class, neutral: false)
        400.times do
          step = game.round.active_step
          break if step.instance_of?(step_class)

          entity = game.current_entity
          game.process_action(frost_bot_action(game, step, entity, step.actions(entity), neutral: neutral))
        end
        expect(game.round.active_step).to be_an_instance_of(step_class)
      end

      def render_frost(game, tab = '')
        player = game.active_players.first
        player = player.owner unless player.player?
        render(
          app_route: "/game/1#{tab}",
          game_data: {
            id: 1,
            user: { id: player.id, name: player.name },
            players: game.players.sort_by(&:id).map { |p| { id: p.id, name: p.name } },
            title: 'Frost 1831',
            actions: game.actions.map(&:to_h),
            loaded: true,
          },
          user: { id: player.id, name: player.name, settings: { consent: true } },
        )
      end

      it 'renders the map to choose the stations of an Intervention' do
        game = frost_game_until_float
        frost_play_until(game, Engine::Game::GFrost1831::Step::Intervention)

        expect(render_frost(game)).to include('New Grand Junction is being intervened.',
                                              'Choose which faction between Guardians and Expansionists receives the station.',
                                              'map-hexes')
      end

      it 'renders the choice of the first Faction to operate' do
        game = frost_game_until_float
        frost_play_until(game, Engine::Game::GFrost1831::Step::FirstOperatingFaction, neutral: true)

        expect(render_frost(game)).to include('Which Faction operates first?', 'Technicians', 'Lords')
      end

      it 'renders the Influence Arena when players use Influence before the Turmoil' do
        game = frost_game_until_float
        400.times do
          step = game.round.active_step
          break if step.is_a?(Engine::Game::GFrost1831::Step::PreTurmoilInfluence)

          entity = game.current_entity
          actions = step.actions(entity)
          train = game.depot.min_depot_train
          game.process_action(
            if actions.include?('buy_train') && entity.cash >= train.price && step.room?(entity)
              Engine::Action::BuyTrain.new(entity, train: train, price: train.price)
            else
              frost_bot_action(game, step, entity, actions)
            end
          )
        end
        expect(game.round.active_step).to be_a(Engine::Game::GFrost1831::Step::PreTurmoilInfluence)

        expect(render_frost(game)).to include('Use Influence before the Turmoil', 'Influence Arena', '→')
      end

      it 'renders the turn of a Faction' do
        game = frost_game_until_float
        frost_play_until(game, Engine::Game::GFrost1831::Step::FactionAction)

        expect(render_frost(game)).to include('Lay Track or Place a Base', 'Skip (Track/Base)',
                                              'Lay yellow tile (plain): 1 Influence', 'Place a base: 5 Influence')
      end

      it 'renders the price movement chart and the train events' do
        game = frost_game_until_float

        expect(render_frost(game, '#market')).to include('Main Supporter of the Governing Faction during Turmoil',
                                                         'Faction Favor, sending Influence')
        expect(render_frost(game, '#info')).to include('Parliament Opens', 'Turmoil', 'Blizzard')
      end

      it 'renders the Supporter Bypass in the train-buying step' do
        game = frost_game_until_float
        400.times do
          step = game.round.active_step
          entity = game.current_entity
          break if step.is_a?(Engine::Game::GFrost1831::Step::BuyTrain) && step.actions(entity).include?('choose')

          game.process_action(frost_bot_action(game, step, entity, step.actions(entity)))
        end

        expect(render_frost(game)).to include('Upgrade Trains', 'Influence by', '◆')
      end

      it 'renders the Proposal of a Voting Round with the regulations in the help' do
        game = frost_game_until_float
        frost_play_until(game, Engine::Game::GFrost1831::Step::Proposal)

        expect(render_frost(game)).to include('Criterion', 'R1. Track Laying: Normal (£0 + £20)',
                                              'R4. Favor: Normal (-2 / -4)', 'Voting order: ')
      end

      it 'renders the vote on the proposed criterion' do
        game = frost_game_until_float
        frost_play_until(game, Engine::Game::GFrost1831::Step::Vote)

        expect(render_frost(game)).to include('R1. Track Laying Vote', 'Loosen (0◆)', 'Tighten (0◆)',
                                              'R1. Track Laying: Normal (£0 + £20)', 'Voting order: ')
      end

      it 'renders the Favor ability of the operating Corporation' do
        game = frost_game_until_float
        favor = game.companies.find { |c| game.favor?(c) }
        400.times do
          break if game.round.is_a?(Engine::Round::Operating) && !game.round.actions_for(favor).empty?

          step = game.round.active_step
          entity = game.current_entity
          game.process_action(frost_bot_action(game, step, entity, step.actions(entity)))
        end
        expect(game.round.actions_for(favor)).to eq(%w[choose_ability])

        expect(render_frost(game)).to include("Favor (#{favor.owner.name})")
      end
    end

    def render_game_at_action(data, action_count, string, suffix = '')
      data['actions'] = data['actions'].take(action_count) if action_count
      data[:loaded] = true
      needs = {
        game_data: data,
        user: data['user'].merge(settings: { consent: true }),
      }

      html = render(titles: [data['title']], app_route: "/game/#{needs[:game_data]['id']}#{suffix}", **needs)
      strings = Array(string)
      strings.each do |str|
        if /^!!/.match?(str)
          expect(html).not_to include(str.slice(2..))
        else
          expect(html).to include(str)
        end
      end
    end

    def render_game(jsonfile, action_count, string)
      data = JSON.parse(File.read(jsonfile))
      render_game_at_action(data, action_count, string)
    end

    TEST_CASES.each do |game, game_id, actions|
      dir = Engine.meta_by_title(game).fixture_dir_name
      data = JSON.parse(File.read("spec/fixtures/#{dir}/#{game_id}.json"))
      actions.each do |action_config|
        action, step, string = action_config
        describe "#{game} #{game_id}" do
          it "renders #{step} #{action}" do
            render_game_at_action(data.dup, action, string)
          end
        end
      end
    end

    AUTO_ACTIONS_TEST_CASES.each do |game, game_id, actions|
      data = JSON.parse(File.read("spec/fixtures/#{game}/#{game_id}.json"))
      actions.each do |action_config|
        action, step, string = action_config
        describe "#{game} #{game_id}" do
          it "renders auto #{step} #{action}" do
            render_game_at_action(data.dup, action, string, '#auto')
          end
        end
      end
    end

    it 'colors an 18OE double town a route reaches only across the sea' do
      fixture = JSON.parse(File.read('public/fixtures/18OE/full_game_7p.json'))
      script = <<~RUBY
        require_tree 'engine/game/g_18_oe'
        game = Engine::Game.load(JSON.parse(#{fixture.to_json.inspect}), at_action: 971)
        train = game.route_trains(game.corporation_by_id('RCP')).first
        route = Engine::Route.new(game, game.phase, train, routes: [])
        route.routes = [route]
        route.touch_node(game.hex_by_id('Z1').tile.cities.first)
        route.touch_node(game.hex_by_id('AC6').tile.double_towns.first)
        [route.revenue, View::Game::Hex.html(hex: game.hex_by_id('AC6'), routes: [route], game: game)]
      RUBY
      revenue, html = subject.context(['18OE']).eval(Opal.compile(script))

      expect(revenue).to eq(50)
      expect(html.scan('fill="#A40122"').size).to eq(2)
    end

    it 'highlights the 18OE port hexes GWR can use in the run routes step' do
      fixture = JSON.parse(File.read('public/fixtures/18OE/full_game_7p.json'))
      data = fixture.merge('actions' => fixture['actions'].take_while { |a| a['id'] <= 948 })
      html = render(titles: ['18OE'], app_route: '/game/1', game_data: data,
                    user: { 'id' => 1, 'name' => 'Player 1', 'settings' => { 'consent' => true } })
      game = Engine::Game.load(fixture, at_action: 948, strict: true)
      hexes = game.hexes.reject(&:ignore_for_axes)
      start_x = hexes.map(&:x).min + 1
      start_y = hexes.map(&:y).min + 1
      opacity = lambda do |hex_id|
        hex = game.hex_by_id(hex_id)
        x = (((100 * Math.sqrt(3) / 2) * (hex.x - start_x + 1)) + 100).round(2)
        y = ((150 * (hex.y - start_y + 1)) + 100).round(2)
        tag = html[/<g transform="translate\(#{Regexp.escape(x.to_s)}, #{Regexp.escape(y.to_s)}\)[^>]*>/]
        tag&.match(/opacity="([^"]+)"/)&.[](1)
      end

      expect(opacity.call('L21')).to eq('1')
      expect(opacity.call('Z29')).to eq('0.5')
    end

    it 'renders tutorial to the end' do
      render_game('public/assets/tutorial.json', nil, 'Good luck and have fun!')
    end
  end

  describe 'review from your last turn' do
    def run_history_script(body, action: nil)
      needs = <<~RUBY
        user = game_data['players'].first.merge('settings' => { 'consent' => true })
        needs = { app_route: '/game/314', game_data: game_data, user: user }
      RUBY
      run_1889_script(needs + body, action: action) do |data|
        submitter_id = data['players'].first['id']
        data['actions'].each { |a| a['user'] = (a['id'] % 10).zero? ? submitter_id : nil }
      end
    end

    it 'links to the last move the user submitted' do
      html = run_history_script('App.html(**needs)', action: '95')
      link = html[%r{<a[^>]*id="hist_Shift\+ArrowLeft"[^>]*>Review from My Last Turn</a>}]

      expect(link).to include('href="/game/314?action=450"')
    end

    it 'counts a move as yours before the server has saved it' do
      results = run_history_script(<<~RUBY)
        next_move = game_data['actions'][95]
        game_data['actions'] = game_data['actions'].first(95)
        game = Engine::Game.load(game_data)
        user = { 'id' => game.valid_actors(Engine::Action::Base.action_from_h(next_move, game)).first.id }
        game_data['actions'].each { |action| action['user'] = user['id'] }
        posted = []
        connection = Object.new
        connection.define_singleton_method(:post) { |_url, params| posted << params['type'] }
        page = Class.new(Snabberb::Component) do
          include View::Game::Actionable
          def store(*, **); end
        end
        needs = { app_route: '/game/314', game: game, game_data: game_data, user: user }
        master_mode_lines = -> { game.log.count { |line| line.message.to_s.include?('Master Mode') } }
        lines_before = master_mode_lines.call
        page.new(nil, connection: connection, **needs).process_action(Engine::Action::Base.action_from_h(next_move, game))
        links = -> { View::Game::HistoryControls.html(**needs).scan('Review from My Last Turn').size }
        after_mine = links.call
        game_data['actions'].last['user'] = 0
        [posted, game_data['actions'].size, after_mine, links.call, master_mode_lines.call - lines_before].to_n
      RUBY

      expect(results).to eq([['dividend'], 96, 0, 1, 0])
    end

    it 'takes over Shift and the left arrow only when there is a link to follow' do
      results = run_history_script(<<~RUBY)
        `globalThis.clicked = []`
        `globalThis.document = {
          activeElement: { localName: 'div' },
          getElementById: function(id) {
            return linked && id == 'hist_Shift+ArrowLeft' ? { click: function() { clicked.push(id) } } : null
          },
        }`
        page = View::GamePage.new(nil, **needs)
        prevented = [true, false].map do |linked|
          `globalThis.linked = \#{linked}`
          event = `{
            key: 'ArrowLeft',
            prevented: false,
            getModifierState: function(name) { return name == 'Shift' },
            preventDefault: function() { this.prevented = true },
          }`
          page.hotkey_check(event)
          `event.prevented`
        end
        [prevented, `clicked`].to_n
      RUBY

      expect(results).to eq([[true, false], ['hist_Shift+ArrowLeft']])
    end
  end

  describe 'live updates' do
    def subscribed_paths(search)
      run_1889_script(<<~RUBY, action: search)
        paths = []
        connection = Object.new
        connection.define_singleton_method(:subscribe) { |path, &_block| paths << path }
        App.html(connection: connection, app_route: '/game/314', game_data: game_data)
        paths.to_n
      RUBY
    end

    it 'subscribes to the game from its current action' do
      expect(subscribed_paths(nil)).to eq(['/game/314'])
    end

    it 'subscribes to the game from a link to an earlier action' do
      expect(subscribed_paths('95')).to eq(['/game/314'])
    end

    def action_types_after_live_update(refresh:, local_message: true)
      run_1889_script(<<~RUBY)
        server_data = game_data.merge('actions' => game_data['actions'].dup)
        move = game_data['actions'].pop
        receive = nil
        connection = Object.new
        connection.define_singleton_method(:subscribe) { |_, &block| receive = block }
        connection.define_singleton_method(:get) { |_, &block| block.call(server_data) }
        app = App.new(nil, connection: connection, app_route: '/game/314', game_data: game_data)
        app.html

        game = app.store[:game]
        prior_id = game.current_action_id
        if #{local_message}
          game.process_action({ 'type' => 'message', 'entity_type' => 'player',
                                'entity' => game.players.first.id, 'message' => 'Local chat' })
          local_action = game.raw_actions.last
          app.store[:game_data]['actions'] << local_action
          prior_id = local_action['id']
        end
        notice = #{refresh} ? { 'id' => move['id'], 'refresh' => true } : move
        receive.call(notice)
        [move['id'] - prior_id, app.store[:game].raw_actions.last['type']].to_n
      RUBY
    end

    it 'loads the server move when a local message has already used its id' do
      expect(action_types_after_live_update(refresh: false)).to eq([0, 'bankrupt'])
    end

    it 'applies a sealed-bid refresh when a local message has already used its id' do
      expect(action_types_after_live_update(refresh: true)).to eq([0, 'bankrupt'])
    end

    it 'fetches the next move when a sealed-bid notification arrives with just its id' do
      expect(action_types_after_live_update(refresh: true, local_message: false)).to eq([1, 'bankrupt'])
    end

    def run_1841_auction_script(body, pin: nil)
      fixture = JSON.parse(File.read('public/fixtures/1841/132002.json'))
      data = fixture.merge('status' => 'active', 'loaded' => true, 'actions' => [],
                           'settings' => fixture['settings'].merge('optional_rules' => ['version_1'], 'pin' => pin))
      script = <<~RUBY
        # backtick_javascript: true
        require 'app'
        require_tree 'engine/game/g_1841'
        `globalThis.URLSearchParams = function() { this.get = function() { return null } }`
        game_data = JSON.parse(#{data.to_json.inspect})
        engine = Engine::Game.load(game_data)
        #{body}
      RUBY
      assets_for(['1841']).context(['1841']).eval(Opal.compile(script))
    end

    [nil, 'abc123'].each do |pin|
      it "submits a blind bid through the #{pin ? 'pinned' : 'server-resolved'} game path" do
        posted, amount = run_1841_auction_script(<<~RUBY, pin: pin)
          entity = engine.current_entity
          user = { 'id' => entity.id, 'name' => entity.name, 'settings' => { 'consent' => true } }
          bid = Engine::Action::BlindBid.new(entity, bids: [20, *Array.new(engine.companies.size - 1, 0)])
          confirmed = engine.process_action(bid, add_auto_actions: true).raw_actions.last
          confirmed = confirmed.merge('bids' => Array.new(bid.bids.size, 0))
          server_data = game_data.merge('actions' => [confirmed])

          posted = nil
          app = nil
          connection = Object.new
          connection.define_singleton_method(:subscribe) { |_, &_receive| }
          connection.define_singleton_method(:safe_post) do |url, params, &complete|
            posted = [url, params['type'], params['bids'].first, params.key?('meta'), app.store[:game].current_action_id]
            complete.call(server_data)
          end
          connection.define_singleton_method(:post) do |url, params, &_complete|
            posted = [url, params['type'], params['bids'].first, params.key?('meta'), app.store[:game].current_action_id]
          end
          app = App.new(nil, connection: connection, app_route: '/game/132002', game_data: game_data, user: user)
          app.html
          game = app.store[:game]
          form = View::Game::BlindBid.new(app, game: game, game_data: game_data, user: user, connection: connection)
          form.process_action(Engine::Action::BlindBid.new(game.current_entity, bids: bid.bids))
          [posted, app.store[:game].raw_actions.last['bids'].first].to_n
        RUBY

        expect(posted).to eq(['/game/132002/action', 'blind_bid', 20, !pin.nil?, pin ? 1 : 0])
        expect(amount).to eq(pin ? 20 : 0)
      end
    end

    it 'disables Undo after bids are revealed' do
      disabled = run_1841_auction_script(<<~RUBY)
        bids = [20, *Array.new(engine.companies.size - 1, 0)]
        engine.players.size.times do
          engine.process_action(Engine::Action::BlindBid.new(engine.current_entity, bids: bids), add_auto_actions: true)
        end
        actions = engine.raw_actions
        render = lambda do |history|
          data = game_data.merge('actions' => history)
          button = View::Game::UndoButton.new(nil, game: Engine::Game.load(data), game_data: data)
          button.render.JS['data'].JS['attrs'].JS['disabled']
        end
        [render.call(actions), render.call(actions[0...-1] + [actions.last.merge('reveals' => true)])].to_n
      RUBY

      expect(disabled).to eq([false, true])
    end
  end

  describe 'AutoRouter#compute' do
    def run_autorouter_script(body, at_action: 374, fixture: '1889/962', titles: ['1889'])
      data = File.read("public/fixtures/#{fixture}.json")
      requires = titles.map { |title| "require_tree 'engine/game/#{Engine.meta_by_title(title).fs_name}'" }.join("\n")
      script = <<~RUBY
        # backtick_javascript: true
        #{requires}
        `globalThis.performance = { now: function() { return Date.now(); } }`
        `globalThis.pendingFrames = []`
        `globalThis.requestAnimationFrame = function(callback) { pendingFrames.push(callback); return pendingFrames.length; }`
        `globalThis.flushFrame = function() { var queued = pendingFrames; pendingFrames = []; queued.forEach(function(callback) { callback(0); }); return queued.length; }`

        def flush_frame
          raise 'no frame queued' unless `flushFrame()`.positive?
        end

        def flush_frames
          count = 0
          while `flushFrame()`.positive?
            count += 1
            raise 'frames never stopped' if count > 1000
          end
          count
        end

        def slow_down_start_nodes(graph, walked_nodes = [])
          walk_token = graph.method(:walk_token)
          graph.define_singleton_method(:walk_token) do |node, **opts, &block|
            if opts[:links]
              walked_nodes << node
              `var start = Date.now(); while (Date.now() - start < 40) {}`
            end
            walk_token.call(node, **opts, &block)
          end
          walked_nodes
        end

        game = Engine::Game.load(JSON.parse(#{data.inspect}), at_action: #{at_action})
        corp = game.round.active_step.current_entity
        trains = game.route_trains(corp).sort_by(&:price)
        graph = game.graph_for_entity(corp)
        #{body}
      RUBY
      assets_for(titles).context(titles).eval(Opal.compile(script))
    end

    it 'walks one slow start node per frame after the paint, and finds the same routes as #path' do
      walks_per_frame, nodes, found, expected = run_autorouter_script(<<~RUBY)
        summary = lambda do |train_routes|
          train_routes.map do |train, routes|
            [train.id, routes.map { |route| [route.revenue, route.bitfield, route.connection_hex_ids] }]
          end
        end
        expected = summary.call(Engine::AutoRouter.new(game).path(trains, corp).first)

        walked_nodes = slow_down_start_nodes(graph)
        router = Engine::AutoRouter.new(game)
        found = nil
        router.define_singleton_method(:route) { |train_routes, _callback| found = train_routes }
        router.compute(corp)
        walks_per_frame = [walked_nodes.size]
        3.times do
          flush_frame
          walks_per_frame << walked_nodes.size
        end
        flush_frames
        walks_per_frame << walked_nodes.size

        [walks_per_frame, graph.connected_nodes(corp).size, found && summary.call(found), expected]
      RUBY

      expect(walks_per_frame).to eq([0, 0, 1, 2, nodes])
      expect(found).to eq(expected)
    end

    it 'hands the walked routes to the route phase, which yields between frames and calls back with the best routes' do
      fixture = JSON.parse(File.read('public/fixtures/1889/962.json'))
      run_routes = fixture['actions'].find { |action| action['id'] == 379 }
      expected = run_routes['routes'].map { |route| [route['train'], route['connections'].flatten.sort] }

      callback_result = run_autorouter_script(<<~RUBY, at_action: 378)
        callback_result = `{ routes: null, running: null, running_callbacks: 0, frames: 0, frames_before_route: null }`
        `var fakeNow = 0`
        `globalThis.performance = { now: function() { return fakeNow += 31; } }`
        `globalThis.requestAnimationFrame = function(callback) { callback_result.frames += 1; Promise.resolve().then(function() { callback(0); }); return 0; }`

        router = Engine::AutoRouter.new(game)
        route = router.method(:route)
        router.define_singleton_method(:route) do |train_routes, callback|
          `callback_result.frames_before_route = callback_result.frames`
          route.call(train_routes, callback)
        end
        router.compute(corp, route_timeout: 1_000_000, callback: lambda { |routes|
          `callback_result.running_callbacks += 1` if router.running
          `callback_result.routes = \#{routes.map { |route| [route.train.id, route.connection_hex_ids.sort] }}`
          `callback_result.running = \#{router.running}`
        })
        callback_result
      RUBY

      expect(callback_result['frames_before_route']).not_to be_nil
      expect(callback_result['frames']).to be > callback_result['frames_before_route']
      expect(callback_result['running_callbacks']).to be > 0
      expect(callback_result['routes']).to match_array(expected)
      expect(callback_result['running']).to be(false)
    end

    [
      ['adds connection and coal bonuses to the total in 18NY 1st Edition',
       '18NY1stEdition/18NY1stEdition_game_end_bank', 653, ['18NY', '18NY 1st Edition'], 620],
      ['adds connection and coal bonuses to the total in 18NY', '18NY/110841', 1402, ['18NY'], 500],
    ].each do |description, fixture, at_action, titles, expected|
      it "finds the best routes when the game #{description}" do
        result = run_autorouter_script(<<~RUBY, at_action: at_action, fixture: fixture, titles: titles)
          result = `{ revenue: null }`
          `globalThis.requestAnimationFrame = function(callback) { Promise.resolve().then(function() { callback(0); }); return 0; }`

          router = Engine::AutoRouter.new(game)
          router.compute(corp, route_timeout: 1_000_000, callback: lambda { |routes|
            `result.revenue = \#{game.routes_revenue(routes)}` unless router.running
          })
          result
        RUBY

        expect(result['revenue']).to eq(expected)
      end
    end

    it 'reports an error from a game while preparing the search, stops, and calls back once' do
      result = run_autorouter_script(<<~RUBY)
        result = `{ flashes: null, running: null, callbacks: 0, routes: null }`
        `globalThis.requestAnimationFrame = function(callback) { Promise.resolve().then(function() { callback(0); }); return 0; }`
        game.define_singleton_method(:routes_revenue) { |_| raise StandardError, 'broken setup' }

        flashes = []
        router = Engine::AutoRouter.new(game, ->(message) { flashes << message })
        router.compute(corp, callback: lambda { |routes|
          `result.callbacks += 1`
          `result.flashes = \#{flashes}`
          `result.running = \#{router.running}`
          `result.routes = \#{routes.size}`
        })
        result
      RUBY

      expect(result['flashes']).to contain_exactly(
        match(/\AAuto route selection failed to complete \(.*broken setup\)\z/)
      )
      expect(result['running']).to be(false)
      expect(result['callbacks']).to eq(1)
      expect(result['routes']).to eq(0)
    end

    it 'reports an error from a game during the route search, stops, and calls back once' do
      result = run_autorouter_script(<<~RUBY)
        result = `{ flashes: null, running: null, callbacks: 0, routes: null }`
        `globalThis.requestAnimationFrame = function(callback) { Promise.resolve().then(function() { callback(0); }); return 0; }`
        flashes = []
        router = Engine::AutoRouter.new(game, ->(message) { flashes << message })
        searching = false
        real_revenue = router.method(:real_revenue)
        router.define_singleton_method(:real_revenue) do |routes|
          searching = true
          real_revenue.call(routes)
        end
        routes_revenue = game.method(:routes_revenue)
        game.define_singleton_method(:routes_revenue) do |routes|
          raise StandardError, 'broken search' if searching

          routes_revenue.call(routes)
        end
        router.compute(corp, callback: lambda { |routes|
          `result.callbacks += 1`
          `result.flashes = \#{flashes}`
          `result.running = \#{router.running}`
          `result.routes = \#{routes.size}`
        })
        result
      RUBY

      expect(result['flashes']).to contain_exactly(
        match(/\AAuto route selection failed to complete \(.*broken search\)\z/)
      )
      expect(result['running']).to be(false)
      expect(result['callbacks']).to eq(1)
      expect(result['routes']).to eq(0)
    end

    it 'reports an error from the final route revenue calculation, stops, and calls back once' do
      result = run_autorouter_script(<<~RUBY)
        result = `{ flashes: null, running: null, callbacks: 0, routes: null }`
        `globalThis.requestAnimationFrame = function(callback) { Promise.resolve().then(function() { callback(0); }); return 0; }`
        flashes = []
        router = Engine::AutoRouter.new(game, ->(message) { flashes << message })
        routes_revenue = game.method(:routes_revenue)
        game.define_singleton_method(:routes_revenue) do |routes|
          raise StandardError, 'broken final revenue' unless router.running

          routes_revenue.call(routes)
        end
        router.compute(corp, route_timeout: 1_000_000, callback: lambda { |routes|
          `result.callbacks += 1`
          `result.flashes = \#{flashes}`
          `result.running = \#{router.running}`
          `result.routes = \#{routes.size}`
        })
        result
      RUBY

      expect(result['flashes']).to contain_exactly(
        match(/\AAuto route selection failed to complete \(.*broken final revenue\)\z/)
      )
      expect(result['running']).to be(false)
      expect(result['callbacks']).to eq(1)
      expect(result['routes']).to be > 0
    end

    it 'stops walking between frames once stopped mid-walk' do
      walks_before_stop, walks_after_stop, routed = run_autorouter_script(<<~RUBY)
        walked_nodes = slow_down_start_nodes(graph)
        router = Engine::AutoRouter.new(game)
        routed = false
        router.define_singleton_method(:route) { |*| routed = true }
        router.compute(corp)
        3.times { flush_frame }
        router.running = false
        walks_before_stop = walked_nodes.size
        flush_frames
        [walks_before_stop, walked_nodes.size, routed]
      RUBY

      expect(walks_before_stop).to eq(2)
      expect(walks_after_stop).to eq(2)
      expect(routed).to be(false)
    end

    it 'counts only walking time, not the wait between frames, toward the path timeout' do
      results = run_autorouter_script(<<~RUBY)
        walked_nodes = slow_down_start_nodes(graph)
        [2, 0.1].map do |path_timeout|
          walked_nodes.clear
          flashes = []
          router = Engine::AutoRouter.new(game, ->(message) { flashes << message })
          routed = false
          router.define_singleton_method(:route) { |*| routed = true }
          router.compute(corp, path_timeout: path_timeout)
          frames = 0
          until routed || frames > 100
            flush_frame
            frames += 1
            `var start = Date.now(); while (Date.now() - start < 200) {}`
          end
          [flashes.any? { |message| message.include?('PATH TIMEOUT') }, routed, walked_nodes.size]
        end + [graph.connected_nodes(corp).size]
      RUBY
      idle_run, short_run, nodes = results

      expect(idle_run).to eq([false, true, nodes])
      expect(short_run[0..1]).to eq([true, true])
      expect(short_run[2]).to be < nodes
    end

    it 'reports any unexpected error from the path search, stops, and keeps the routes passed in' do
      failures = run_autorouter_script(<<~RUBY)
        path_routes = Engine::AutoRouter.new(game).path(trains, corp).first
        walk_token = graph.method(:walk_token)
        route_trains = game.method(:route_trains)
        failure = nil
        graph.define_singleton_method(:walk_token) do |node, **opts, &block|
          raise NoMethodError, 'broken title code' if failure == :ruby && opts[:links]
          `null.foo()` if failure == :native && opts[:links]

          walk_token.call(node, **opts, &block)
        end
        game.define_singleton_method(:route_trains) do |entity|
          raise ArgumentError, 'broken setup' if failure == :setup
          raise NotImplementedError, 'missing title hook' if failure == :not_standard_error

          route_trains.call(entity)
        end

        %i[ruby native setup not_standard_error].map do |kind|
          failure = kind
          routes = [path_routes[trains.first].first]
          flashes = []
          router = Engine::AutoRouter.new(game, ->(message) { flashes << message })
          callback_routes = nil
          router.compute(corp, routes: routes, callback: ->(passed) { callback_routes = passed })
          flush_frames
          [flashes, router.running, callback_routes.equal?(routes)]
        end
      RUBY

      expect(failures).to eq([
        [['Auto route path walk failed to complete (broken title code)'], false, true],
        [["Auto route path walk failed to complete (Cannot read properties of null (reading 'foo'))"], false, true],
        [['Auto route path walk failed to complete (broken setup)'], false, true],
        [['Auto route path walk failed to complete (missing title hook)'], false, true],
      ])
    end
  end
end
