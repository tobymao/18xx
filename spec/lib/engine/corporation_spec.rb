# frozen_string_literal: true

require './spec/spec_helper'

module Engine
  describe Corporation do
    let(:corporation_1) { Engine::Corporation.new(sym: 'a', name: 'a', tokens: []) }
    let(:corporation_2) { Engine::Corporation.new(sym: 'b', name: 'b', tokens: []) }
    let(:corporation_3) { Engine::Corporation.new(sym: 'c', name: 'c', tokens: []) }
    let(:corporation_4) { Engine::Corporation.new(sym: 'd', name: 'd', tokens: []) }
    let(:corporations) { [corporation_1, corporation_2, corporation_3, corporation_4] }

    let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
    let(:market) { game.stock_market }
    let(:share_price_100) { market.market[1][4] }
    let(:share_price_100_r) { market.market[2][5] }
    let(:share_price_110) { market.market[0][4] }

    describe 'share class' do
      let(:custom_share_class) { Class.new(Engine::Share) }

      it 'builds its shares from Engine::Share by default' do
        expect(corporation_1.shares.map(&:class).uniq).to eq([Engine::Share])
      end

      it 'builds all of its shares from the share class it is given' do
        corporation = Engine::Corporation.new(sym: 'e', name: 'e', tokens: [], share_class: custom_share_class)

        expect(corporation.shares.size).to eq(Engine::Corporation::SHARES.size)
        expect(corporation.shares.map(&:class).uniq).to eq([custom_share_class])
        expect(corporation.presidents_share).to be_a(custom_share_class)
      end

      it 'is given the game\'s SHARE_CLASS' do
        game_class = Class.new(Engine::Game::G1889::Game) { const_set(:SHARE_CLASS, Class.new(Engine::Share)) }
        game = game_class.new(%w[a b c])

        expect(game.corporations.flat_map(&:shares).map(&:class).uniq).to eq([game_class::SHARE_CLASS])
      end

      it 'defaults to Engine::Share for a game' do
        expect(game.corporations.flat_map(&:shares).map(&:class).uniq).to eq([Engine::Share])
      end
    end

    describe '#<=>' do
      it 'should sort' do
        expect(share_price_100.price).to eq(100)
        expect(share_price_100_r.price).to eq(100)
        expect(share_price_110.price).to eq(110)
        game.par_corporation(corporation_1, share_price_100)
        game.par_corporation(corporation_2, share_price_100)
        game.par_corporation(corporation_3, share_price_100_r)
        game.par_corporation(corporation_4, share_price_110)
        expect(corporations.sort).to eq([corporation_4, corporation_3, corporation_1, corporation_2])
      end

      it 'should sort inverse' do
        expect(share_price_100.price).to eq(100)
        expect(share_price_100_r.price).to eq(100)
        expect(share_price_110.price).to eq(110)
        game.par_corporation(corporation_2, share_price_100)
        game.par_corporation(corporation_1, share_price_100)
        game.par_corporation(corporation_3, share_price_100_r)
        game.par_corporation(corporation_4, share_price_110)
        expect(corporations.sort).to eq([corporation_4, corporation_3, corporation_2, corporation_1])
      end
    end
  end
end
