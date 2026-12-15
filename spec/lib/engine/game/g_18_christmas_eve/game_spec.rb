# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18ChristmasEve::Game do
  describe 'gifting a presidency' do
    let(:game) { described_class.new(%w[a b c d]) }
    let(:giver) { game.players[0] }
    let(:receiver) { game.players[1] }
    let(:other_player) { game.players[2] }
    let(:corporation) { game.corporation_by_id('PLE') }
    let(:round) { double('round', presidencies_gifted: []) }
    let(:step) { Engine::Game::G18ChristmasEve::Step::BuySellParGiftShares.new(game, round) }

    def give_two_ipo_shares(player)
      two_shares = corporation.ipo_shares.reject(&:president).first(2)
      game.share_pool.transfer_shares(Engine::ShareBundle.new(two_shares), player)
    end

    before do
      game.share_pool.transfer_shares(corporation.presidents_share.to_bundle, giver)
      corporation.owner = giver
      allow(step).to receive(:current_entity).and_return(giver)
    end

    it 'makes the chosen player president when another player ties for most shares' do
      give_two_ipo_shares(other_player)

      step.gift(true, receiver, corporation)

      expect(corporation.owner).to eq(receiver)
      expect(receiver.percent_of(corporation)).to eq(20)
      expect(giver.percent_of(corporation)).to eq(0)
      expect(game.share_pool.percent_of(corporation)).to eq(0)
    end

    it 'makes the chosen player president when the giver keeps an equal holding' do
      give_two_ipo_shares(giver)

      step.gift(true, receiver, corporation)

      expect(corporation.owner).to eq(receiver)
      expect(receiver.percent_of(corporation)).to eq(20)
      expect(giver.percent_of(corporation)).to eq(20)
    end
  end
end
