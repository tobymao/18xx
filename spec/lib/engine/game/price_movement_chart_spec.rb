# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Game::PriceMovementChart do
    core_dividend = Step::Dividend
    core_stock_round = Round::Stock

    sale_steps = {
      'Each share sold' => ->(bundle, _president) { bundle.num_shares },
      'Each 10% sold' => ->(bundle, _president) { bundle.percent / 10 },
      'One or more shares sold' => ->(_bundle, _president) { 1 },
      'Each share sold by the president' => ->(bundle, president) { president ? bundle.num_shares : 0 },
      'Each 10% sold by the president' => ->(bundle, president) { president ? bundle.percent / 10 : 0 },
      'One or more shares sold by the president' => ->(_bundle, president) { president ? 1 : 0 },
      'One or more shares sold by another player' => ->(_bundle, president) { president ? 0 : 1 },
      'Shares sold' => ->(_bundle, _president) { 0 },
    }

    charted_classes = GAME_METAS.map { |meta| Engine.game_by_title(meta.title) }
                                .select { |game_class| game_class::DIVIDEND_PRICE_MOVEMENTS }

    def new_game(game_class)
      players = Array.new(game_class.meta::PLAYER_RANGE.max) { |index| "Player #{index + 1}" }
      game_class.new(players)
    end

    def middle_price(game)
      market = game.stock_market
      market.market.flatten.compact.find do |price|
        row, column = price.coordinates
        below = market.one_d? ? 0 : 2
        above = market.one_d? ? 0 : 1
        left = market.one_d? ? 4 : 2
        row >= above && column >= left && market.market.dig(row + below, column) && market.market[row][column + 2]
      end
    end

    def start_corporation(game, share_price = middle_price(game))
      corporation = game.corporations.find { |c| c.ipo_shares.size >= 4 && c.num_market_shares.zero? }
      game.par_corporation(corporation, share_price)
      president, other = game.players
      give_shares(game, corporation, president, 3)
      give_shares(game, corporation, other, 1)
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
      steps, arrow = change.split
      return {} if steps == 'none' || times.zero?

      { arrow => steps.to_i * times }
    end

    def sell(game, corporation, seller, count)
      bundle = ShareBundle.new(seller.shares_of(corporation).reject(&:president).first(count))
      [bundle, movement(corporation) { game.sell_shares_and_change_price(bundle) }]
    end

    define_method(:expect_sales_to_match_chart) do |game|
      corporation = start_corporation(game)
      president, other = game.players
      start = corporation.share_price.coordinates

      { other => 1, president => 2 }.each do |seller, count|
        game.stock_market.move(corporation, start, force: true)
        rows = game.share_sale_price_movements
        bundle, moved = sell(game, corporation, seller, count)
        charted = rows.map { |label, change| charted_movement(change, sale_steps.fetch(label).call(bundle, seller == president)) }

        expect(moved).to eq(charted.reduce({}, :merge))
      end
    end

    it 'charts the titles that opt in' do
      expect(charted_classes.map(&:title)).to include('1830', '1889', '18FL')
    end

    charted_classes.each do |game_class|
      describe game_class.title do
        let(:game) { new_game(game_class) }
        let(:stock_round_class) { game.send(:stock_round).class }
        let(:dividend_class) do
          game.send(:operating_round, 1).steps.find { |step| step.is_a?(core_dividend) }.class
        end

        it 'only uses the standard dividend rows with the core dividend rules' do
          next unless game.dividend_price_movements == described_class::STANDARD_DIVIDEND_PRICE_MOVEMENTS

          %i[share_price_change dividend_options change_share_price].each do |name|
            expect(dividend_class.instance_method(name).owner).to eq(core_dividend)
          end
        end

        it 'only generates stock round rows for the core stock round rules' do
          %i[finish_round sold_out? sold_out_stock_movement].each do |name|
            expect(stock_round_class.instance_method(name).owner).to eq(core_stock_round)
          end
          %i[sold_out? sold_out_increase? sold_out_stock_movement sell_shares_and_change_price].each do |name|
            expect(game_class.instance_method(name).owner).to eq(Game::Base)
          end
        end

        it 'uses a market the generated arrows describe' do
          expect(game.stock_market.hex_market?).to be(false)
          expect(game.stock_market.zigzag).to be_nil
          expect(game_class::SOLD_OUT_TOP_ROW_MOVEMENT).to eq(:none)
        end

        it 'charts share sales as they move the price' do
          expect_sales_to_match_chart(game)
        end

        it 'charts sold out corporations as they move the price' do
          corporation = start_corporation(game)
          give_shares(game, corporation, game.players.last, corporation.ipo_shares.size)
          moved = movement(corporation) { game.send(:stock_round).send(:finish_round) }

          expect(moved).to eq(charted_movement(game.sold_out_price_movements.first.last))
        end
      end
    end

    { '1889' => 'a 2D market', '18FL' => 'a linear market' }.each do |title, market|
      %i[
        down_share down_per_10 down_block down_block_pres left_share left_share_pres left_block left_block_pres
        left_per_10_if_pres_else_left_one none
      ].each do |sell_movement|
        it "charts #{sell_movement} sales on #{market}" do
          game = new_game(Engine.game_by_title(title))
          allow(game).to receive(:sell_movement).and_return(sell_movement)

          expect_sales_to_match_chart(game)
        end
      end

      { down_share: 2, down_block: 1, left_block: 1 }.each do |pool_share_drop, times|
        it "charts a #{pool_share_drop} drop for shares in the market on #{market}" do
          game_class = Engine.game_by_title(title)
          stub_const("#{game_class}::POOL_SHARE_DROP", pool_share_drop)
          game = new_game(game_class)
          corporation = start_corporation(game)
          bundle = ShareBundle.new(game.players.first.shares_of(corporation).reject(&:president))
          game.share_pool.sell_shares(bundle)
          moved = movement(corporation) { game.send(:stock_round).send(:finish_round) }

          expect(moved).to eq(charted_movement(game.pool_share_price_movements.first.last, times))
        end
      end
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

    it 'has no chart for a title that does not describe its dividends' do
      game = new_game(Engine.game_by_title('1889'))
      allow(game).to receive(:dividend_price_movements).and_return(nil)

      expect(game.price_movement_chart).to be_nil
    end

    describe '18FL dividends' do
      let(:game) { new_game(Engine.game_by_title('18FL')) }
      let(:corporation) { start_corporation(game) }
      let(:step) { game.send(:operating_round, 1).steps.find { |s| s.is_a?(core_dividend) } }
      let(:rows) { game.dividend_price_movements.to_h }

      def dividend_movement(corporation, step, revenue)
        movement(corporation) { step.change_share_price(corporation, step.share_price_change(corporation, revenue)) }
      end

      {
        'Dividend 0 or withheld' => 0,
        'Dividend < share price' => 0.5,
        'Dividend ≥ share price' => 1,
        'Dividend ≥ 2x share price' => 2,
      }.each do |label, multiple|
        it "charts #{label}" do
          revenue = (corporation.share_price.price * multiple).to_i

          expect(dividend_movement(corporation, step, revenue)).to eq(charted_movement(rows.fetch(label)))
        end
      end

      it 'charts a 5-share corporation at its maximum price' do
        max_price = game.stock_market.market.first.find { |price| price.types.include?(:max_price) }
        game.stock_market.move(corporation, max_price.coordinates, force: true)
        label = 'Dividend paid by a 5-share corporation at its maximum price'

        expect(corporation.type).to eq(:five_share)
        expect(dividend_movement(corporation, step, max_price.price * 2)).to eq(charted_movement(rows.fetch(label)))
      end
    end
  end
end
