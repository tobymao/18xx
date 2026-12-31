# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::PriceMovementChart do
    charted_classes = GAME_METAS.map { |meta| Engine.game_by_title(meta.title) }
                                .select { |game_class| game_class.include?(described_class) }
    handwritten_chart_titles = ['1835', '1844', '1847 AE', '1848', '1849', '1849: Kingdom of the Two Sicilies', '1860', '1862',
                                '1862 Solo', '1894', '18Uruguay', 'Frost 1831', 'Steam Over Holland']

    dividend_rates = {
      'Dividend 0 or withheld' => 0,
      'Dividend paid' => 0.5,
      'Dividend < share price' => 0.5,
      'Dividend ≥ share price' => 1,
      'Dividend ≥ 2x share price' => 2,
      'Dividend ≥ 3x share price' => 3,
      'Dividend ≥ 4x share price' => 4,
    }
    separately_tested_dividends = [
      'Dividend paid by a 5-share corporation at its maximum price',
      'Civil War affects a corporation with one train',
    ]
    separately_tested_dividend_steps = %w[18TN]
    separately_tested_sold_out_rules = ['18Chesapeake', '18Chesapeake: Off the Rails', '18VA']

    def new_game(game_class, player_count = game_class.meta::PLAYER_RANGE.max)
      game_class.new(Array.new(player_count) { |index| "Player #{index + 1}" })
    end

    def middle_price(game)
      par_prices = game.stock_market.par_prices
      par_prices[par_prices.size / 2]
    end

    def start_corporation(game, share_price = middle_price(game))
      corporation = game.corporations.find { |c| c.ipo_shares.size >= 4 && c.num_market_shares.zero? }
      game.par_corporation(corporation, share_price)
      give_shares(game, corporation, game.players.first, 3)
      corporation
    end

    def give_shares(game, corporation, player, count)
      corporation.ipo_shares.first(count).each { |share| game.share_pool.transfer_shares(share.to_bundle, player) }
    end

    def movement(corporation)
      old_row, old_column = corporation.share_price.coordinates
      yield
      row, column = corporation.share_price.coordinates
      { '↑' => old_row - row, '↓' => row - old_row, '←' => old_column - column, '→' => column - old_column }
        .select { |_arrow, steps| steps.positive? }
    end

    def charted_movement(change, times = 1)
      change.scan(/(\d+) ([↑↓←→])/).to_h { |steps, arrow| [arrow, steps.to_i * times] }
    end

    def dividend_step(game)
      game.send(:operating_round, 1).steps.find { |step| step.is_a?(Step::Dividend) }
    end

    def dividend_movement(game, corporation, revenue)
      step = dividend_step(game)
      movement(corporation) { step.change_share_price(corporation, step.share_price_change(corporation, revenue)) }
    end

    def charted_dividend_movement(game_class, rate)
      game = new_game(game_class)
      corporation = start_corporation(game)
      dividend_movement(game, corporation, (corporation.share_price.price * rate).to_i)
    end

    def finish_stock_round(game)
      game.send(:stock_round).send(:finish_round)
    end

    it 'charts the titles that opt in' do
      expect(charted_classes.map(&:title)).to include('1830', '1889', '18FL')
    end

    charted_classes.each do |game_class|
      describe game_class.title do
        let(:game) { new_game(game_class) }

        unless separately_tested_dividend_steps.include?(game_class.title)
          it 'only generates dividend rows for the core dividend rules' do
            step = dividend_step(game)
            corporation_rules = step.method(:share_price_change)
            corporation_rules = corporation_rules.super_method if corporation_rules.owner == Step::MinorHalfPay

            expect(corporation_rules.owner).to eq(Step::Dividend)
            expect(step.method(:change_share_price).owner).to eq(Step::Dividend)
          end
        end

        it 'charts dividends as they move the price' do
          rows = game.dividend_price_movements.to_h.except(*separately_tested_dividends)

          expect(rows.to_h { |label, _change| [label, charted_dividend_movement(game_class, dividend_rates.fetch(label))] })
            .to eq(rows.transform_values { |change| charted_movement(change) })
        end

        it 'only generates stock round rows for the core stock round rules' do
          game_rules = %i[sell_movement sell_shares_and_change_price share_price_changed
                          sold_out? sold_out_increase? sold_out_stock_movement]
          round_rules = %i[finish_round corporations_to_move_price sold_out_stock_movement]
          round_rules << :sold_out? unless separately_tested_sold_out_rules.include?(game_class.title)
          stock_round = game.send(:stock_round)

          game_rules.each { |name| expect(game.method(name).owner).to eq(Game::Base) }
          round_rules.each { |name| expect(stock_round.method(name).owner).to eq(Round::Stock) }
        end

        it 'uses a market the generated arrows describe' do
          expect(game.stock_market.hex_market?).to be(false)
          expect(game.stock_market.zigzag).to be_nil
        end

        it 'only has rules the chart covers' do
          expect { game.price_movement_chart }.not_to raise_error
        end

        it 'charts share sales as they move the price' do
          corporation = start_corporation(game)
          bundle = ShareBundle.new(game.players.first.shares_of(corporation).reject(&:president).first(2))
          label, change = game.share_sale_price_movement
          times = label == 'Each share sold' ? bundle.num_shares : 1
          moved = movement(corporation) { game.sell_shares_and_change_price(bundle) }

          expect(moved).to eq(charted_movement(change, times))
        end

        it 'charts sold out corporations as they move the price' do
          corporation = start_corporation(game)
          give_shares(game, corporation, game.players.last, corporation.ipo_shares.size)
          moved = movement(corporation) { finish_stock_round(game) }

          expect(moved).to eq(charted_movement(game.sold_out_price_movement.last))
        end
      end
    end

    handwritten_chart_titles.each do |title|
      it "charts dividends as they move the price in #{title}" do
        game = new_game(Engine.game_by_title(title))
        rows = game.dividend_price_movements
        corporation = game.corporations.first
        corporation.share_price = game.stock_market.market.flatten.compact.find { |share_price| share_price.price == 100 }

        step = dividend_step(game)
        arrows = { left: '←', right: '→' }

        expect(game.price_movement_chart[1, rows.size]).to eq(rows)
        rows.each do |label, change|
          moved = step.share_price_change(corporation, 100 * dividend_rates.fetch(label))

          expect(moved.empty? ? 'none' : "#{moved[:share_times]} #{arrows.fetch(moved[:share_direction])}").to eq(change)
        end
      end
    end

    it 'charts triple jumps' do
      game_class = Engine.game_by_title('18EU')
      stub_const("#{game_class}::DIVIDEND_PRICE_MULTIPLES", [1, 2, 3])
      rows = new_game(game_class).dividend_price_movements.to_h

      expect(rows).to include('Dividend < share price' => 'none', 'Dividend ≥ 3x share price' => '3 →')
      rows.each do |label, change|
        expect(charted_dividend_movement(game_class, dividend_rates.fetch(label))).to eq(charted_movement(change))
      end
    end

    it 'raises for a share sale rule it does not chart' do
      game = new_game(Engine.game_by_title('1889'))
      allow(game).to receive(:sell_movement).and_return(:down_block)

      expect { game.price_movement_chart }.to raise_error(NotImplementedError)
    end

    it 'raises for a price drop for shares in the market' do
      game_class = Engine.game_by_title('1889')
      stub_const("#{game_class}::POOL_SHARE_DROP", :down_block)

      expect { new_game(game_class).price_movement_chart }.to raise_error(NotImplementedError)
    end

    it 'charts the row ends of a 2D market' do
      game = new_game(Engine.game_by_title('1889'))
      market = game.stock_market.market
      right_end = start_corporation(game, market[2].last)
      right_end_move = movement(right_end) { game.stock_market.move_right(right_end) }
      game.stock_market.move(right_end, [2, 0], force: true)
      left_end_move = movement(right_end) { game.stock_market.move_left(right_end) }

      expect(game.market_edge_price_movements.map { |_label, change| charted_movement(change) })
        .to eq([right_end_move, left_end_move])
    end

    it 'has no row ends to chart on a linear market' do
      expect(new_game(Engine.game_by_title('18FL')).market_edge_price_movements).to be_empty
    end

    it 'charts a 5-share 18FL corporation at its maximum price' do
      game = new_game(Engine.game_by_title('18FL'))
      max_price = game.stock_market.share_prices_with_types(%i[max_price]).first
      corporation = start_corporation(game, max_price)
      change = game.dividend_price_movements.to_h.fetch('Dividend paid by a 5-share corporation at its maximum price')

      expect(corporation.type).to eq(:five_share)
      expect(dividend_movement(game, corporation, max_price.price * 2)).to eq(charted_movement(change))
    end

    it 'charts the Civil War in 18TN' do
      game = new_game(Engine.game_by_title('18TN'))
      corporation = start_corporation(game)
      game.buy_train(corporation, game.depot.upcoming.first, :free)
      allow(game).to receive(:current_entity).and_return(corporation)
      game.event_civil_war!
      change = game.dividend_price_movements.to_h.fetch('Civil War affects a corporation with one train')

      expect(dividend_movement(game, corporation, 0)).to eq(charted_movement(change))
    end

    [
      ['2', 0, 'RPTLA in phase 2: any dividend or none'],
      ['2', 2, 'RPTLA in phase 2: any dividend or none'],
      ['3', 0, 'Dividend 0 or withheld'],
      ['3', 0.5, 'RPTLA from phase 3: dividend < share price'],
      ['3', 1, 'Dividend paid'],
      ['3', 2, 'RPTLA from phase 3: dividend ≥ 2x share price'],
    ].each do |phase, rate, label|
      it "charts an RPTLA dividend of #{rate}x its share price in phase #{phase} in 18Uruguay" do
        game = new_game(Engine.game_by_title('18Uruguay'))
        game.phase.next! until game.phase.name == phase
        revenue = (game.rptla.share_price.price * rate).to_i

        expect(dividend_movement(game, game.rptla, revenue))
          .to eq(charted_movement(game.price_movement_chart.to_h.fetch(label)))
      end
    end

    it 'charts corporations sold out in the top row in 18Neb' do
      game = new_game(Engine.game_by_title('18Neb'))
      corporation = start_corporation(game, game.stock_market.market[0][5])
      give_shares(game, corporation, game.players.last, corporation.ipo_shares.size)

      expect(movement(corporation) { finish_stock_round(game) })
        .to eq(charted_movement(game.top_row_price_movements.to_h.fetch('↑ from the top row')))
    end

    it 'charts floating in 18Texas' do
      game = new_game(Engine.game_by_title('18Texas'))
      corporation = start_corporation(game)
      game.bank.spend(1000, corporation)

      expect(movement(corporation) { game.float_corporation(corporation) })
        .to eq(charted_movement(game.other_price_movements.to_h.fetch('Corporation floats')))
    end

    it 'only charts 10-share corporations as sold out in 18VA' do
      game = new_game(Engine.game_by_title('18VA'))
      corporation = game.corporations.find { |c| c.type == :five_share }
      game.par_corporation(corporation, middle_price(game))
      give_shares(game, corporation, game.players.first, corporation.ipo_shares.size)

      expect(game.sold_out?(corporation)).to be(true)
      expect(movement(corporation) { finish_stock_round(game) }).to be_empty
      expect(game.sold_out_price_movement.first).to start_with('10-share corporation')
    end

    ['18Chesapeake', '18Chesapeake: Off the Rails'].each do |title|
      it "charts the 2-player sold out rule in #{title}" do
        game = new_game(Engine.game_by_title(title), 2)
        corporation = start_corporation(game)
        give_shares(game, corporation, game.players.last, 1)
        label, change = game.sold_out_price_movement

        expect(label).to eq('Floated corporation with no shares in the market at end of SR')
        expect(corporation).to be_floated
        expect(game.sold_out?(corporation)).to be(false)
        expect(movement(corporation) { finish_stock_round(game) }).to eq(charted_movement(change))

        give_shares(game, corporation, game.share_pool, 1)
        expect(movement(corporation) { finish_stock_round(game) }).to be_empty
      end
    end

    it "keeps the standard sold out rule in a 2-player Uncle Lachlan's 18 Christmas Eve" do
      game = new_game(Engine.game_by_title("Uncle Lachlan's 18 Christmas Eve"), 2)
      corporation = start_corporation(game)
      give_shares(game, corporation, game.players.last, 1)
      label, change = game.sold_out_price_movement

      expect(label).to eq('Corporation sold out at end of SR')
      expect(corporation).to be_floated
      expect(movement(corporation) { finish_stock_round(game) }).to be_empty

      give_shares(game, corporation, game.players.last, corporation.ipo_shares.size)
      expect(movement(corporation) { finish_stock_round(game) }).to eq(charted_movement(change))
    end
  end
end
