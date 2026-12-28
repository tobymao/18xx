# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G1832::Game do
    let(:optional_rules) { [:historical_order] }
    let(:game) { Game::G1832::Game.new(%w[a b c], optional_rules: optional_rules) }
    let(:buyer) { game.current_entity }
    let(:other_player) { game.players.find { |player| player != buyer } }
    let(:round) { game.round }
    let(:step) { round.active_step }
    let(:par_price) { game.stock_market.par_prices.find { |p| p.price == 100 } }

    def corporation(id)
      game.corporation_by_id(id)
    end

    def start(corporation, shares_sold)
      game.par_corporation(corporation, par_price)
      corporation.ipoed = true
      game.share_pool.buy_shares(other_player, ShareBundle.new([corporation.presidents_share]), exchange: :free)
      others = corporation.ipo_shares.reject(&:president).first(shares_sold)
      game.share_pool.buy_shares(other_player, ShareBundle.new(others), exchange: :free) unless others.empty?
    end

    def float(*ids)
      ids.each { |id| start(corporation(id), 4) }
    end

    def next_share(corporation)
      ShareBundle.new(corporation.ipo_shares.reject(&:president).first)
    end

    def buy(corporation)
      bundle = next_share(corporation)
      round.process_action(
        Action::BuyShares.new(buyer, shares: bundle.shares, share_price: bundle.price_per_share, percent: bundle.percent)
      )
    end

    before { game.send(:next_round!) }

    it 'knows the order the rules list the corporations in' do
      expect(game.class::HISTORICAL_ORDER).to eq(%w[ACL SALR CG GRR SOU A&WP N&W L&N GMO FECR])
      expect(game.class::HISTORICAL_ORDER).to match_array(game.corporations.reject { |c| game.system?(c) }.map(&:id))
    end

    describe 'buying the share that floats a corporation' do
      it 'is blocked until the predecessor has floated' do
        start(corporation('SALR'), 3)

        expect(step.can_buy?(buyer, next_share(corporation('SALR')))).to be(false)
      end

      it 'is allowed once the predecessor has floated' do
        float('ACL')
        start(corporation('SALR'), 3)

        expect(step.can_buy?(buyer, next_share(corporation('SALR')))).to be(true)
      end

      it 'is allowed for the first corporation, which has no predecessor' do
        start(corporation('ACL'), 3)

        expect(step.can_buy?(buyer, next_share(corporation('ACL')))).to be(true)
      end

      it 'is refused when the buy is submitted' do
        start(corporation('SALR'), 3)

        expect { buy(corporation('SALR')) }.to raise_error(GameError)
        expect(corporation('SALR')).not_to be_floated
      end

      it 'is accepted when the buy is submitted after the predecessor floats' do
        float('ACL')
        start(corporation('SALR'), 3)
        buy(corporation('SALR'))

        expect(corporation('SALR')).to be_floated
      end

      it 'needs every predecessor to have floated, not only the one before it' do
        float('ACL', 'CG')
        start(corporation('GRR'), 3)

        expect(corporation('CG')).to be_floated
        expect(step.can_buy?(buyer, next_share(corporation('GRR')))).to be(false)
      end

      it 'needs the corporations that share a historical start year to float in the listed order' do
        float(*%w[ACL SALR GRR SOU A&WP N&W L&N GMO])
        start(corporation('FECR'), 3)

        expect(step.can_buy?(buyer, next_share(corporation('FECR')))).to be(false)
      end

      it 'is allowed for the last corporation once all the others have floated' do
        float(*%w[ACL SALR CG GRR SOU A&WP N&W L&N GMO])
        start(corporation('FECR'), 3)

        expect(step.can_buy?(buyer, next_share(corporation('FECR')))).to be(true)
      end
    end

    describe 'buying shares that do not float a corporation' do
      it 'is allowed once the corporation has floated, whatever its predecessors have done' do
        float('SALR')

        expect(corporation('ACL')).not_to be_floated
        expect(step.can_buy?(buyer, next_share(corporation('SALR')))).to be(true)
      end

      it 'is allowed from the market, since only the initial offering can float a corporation' do
        start(corporation('SALR'), 3)
        share = other_player.shares_of(corporation('SALR')).reject(&:president).first
        game.share_pool.transfer_shares(ShareBundle.new(share), game.share_pool)
        market_share = ShareBundle.new(game.share_pool.shares_of(corporation('SALR')).first)

        expect(step.can_buy?(buyer, market_share)).to be(true)
      end

      it 'is allowed for a system, which is not in the historical order' do
        system = game.corporations.find { |c| game.system?(c) }

        expect(game.historical_order_blocks?(ShareBundle.new(system.shares.first))).to be(false)
      end
    end

    describe 'buying the shares before the one that floats a corporation' do
      it 'is allowed while the predecessor has not floated' do
        start(corporation('SALR'), 2)

        expect(step.can_buy?(buyer, next_share(corporation('SALR')))).to be(true)
      end

      it 'stops at the fifth share, not earlier' do
        start(corporation('SALR'), 2)
        buy(corporation('SALR'))

        expect(corporation('SALR').ipo_owner.percent_of(corporation('SALR'))).to eq(50)
        expect(step.can_buy?(other_player, next_share(corporation('SALR')))).to be(false)
      end
    end

    describe 'starting a corporation' do
      it 'is allowed out of order, since only the share that floats it is held back' do
        entity = buyer
        round.process_action(Action::Par.new(entity, corporation: corporation('FECR'), share_price: par_price))

        expect(corporation('FECR').ipoed).to be(true)
        expect(corporation('FECR').owner).to eq(entity)
      end
    end

    describe 'exchanging P4 for a share' do
      let(:london) { game.london_company }
      let(:exchange_step) { round.steps.find { |s| s.is_a?(Game::G1832::Step::Exchange) } }

      before do
        london.owner = buyer
        buyer.companies << london
      end

      def exchange(corporation)
        share = next_share(corporation).shares.first
        round.process_action(
          Action::BuyShares.new(london, shares: [share], share_price: share.price_per_share, percent: share.percent)
        )
      end

      it 'is blocked when the share would float the corporation before its predecessors' do
        start(corporation('SALR'), 3)

        expect(exchange_step.can_exchange?(london, next_share(corporation('SALR')))).to be(false)
        expect(exchange_step.can_exchange?(london)).to be(false)
      end

      it 'is refused when the exchange is submitted' do
        start(corporation('SALR'), 3)

        expect { exchange(corporation('SALR')) }.to raise_error(GameError)
        expect(corporation('SALR')).not_to be_floated
        expect(game.p4_invested_in).to be_nil
      end

      it 'is allowed once the predecessors have floated' do
        float('ACL')
        start(corporation('SALR'), 3)

        expect(exchange_step.can_exchange?(london, next_share(corporation('SALR')))).to be(true)

        exchange(corporation('SALR'))

        expect(corporation('SALR')).to be_floated
        expect(game.p4_invested_in).to eq(corporation('SALR'))
      end

      it 'is allowed for a share that does not float the corporation' do
        start(corporation('SALR'), 2)

        expect(exchange_step.can_exchange?(london, next_share(corporation('SALR')))).to be(true)
      end

      it 'is still offered when another corporation can take the share' do
        start(corporation('SALR'), 3)
        start(corporation('ACL'), 2)

        expect(exchange_step.can_exchange?(london)).to be(true)
      end

      context 'without the option' do
        let(:optional_rules) { [] }

        it 'lets the share float a corporation out of order' do
          start(corporation('SALR'), 3)

          expect(exchange_step.can_exchange?(london, next_share(corporation('SALR')))).to be(true)
        end
      end
    end

    describe 'telling the players the order' do
      def listed_ids
        game.sorted_corporations.reject { |c| game.system?(c) }.map(&:id)
      end

      it 'lists the corporations in the historical order before any has floated' do
        expect(listed_ids).to eq(game.class::HISTORICAL_ORDER)
      end

      it 'keeps a corporation that has started but not floated in its place' do
        start(corporation('CG'), 1)

        expect(listed_ids).to eq(game.class::HISTORICAL_ORDER)
      end

      it 'moves floated corporations to the front, ordered by share price' do
        float('ACL', 'SALR')
        game.stock_market.move_up(corporation('SALR'))

        expect(listed_ids.first(2)).to eq(%w[SALR ACL])
        expect(listed_ids.drop(2)).to eq(game.class::HISTORICAL_ORDER - %w[ACL SALR])
      end

      it 'lists the systems after the corporations in the order' do
        systems = game.corporations.select { |c| game.system?(c) }

        expect(game.sorted_corporations.last(systems.size)).to match_array(systems)
      end

      it 'says where each corporation comes in the order' do
        names = %w[first second third fourth fifth sixth seventh eighth ninth tenth]

        expect(game.class::HISTORICAL_ORDER.map { |id| game.status_str(corporation(id)) }).to eq(
          names.map { |name| "Floats #{name}" }
        )
      end

      it 'stops saying so once the corporation has floated' do
        float('ACL')

        expect(game.status_str(corporation('ACL'))).to be_nil
        expect(game.status_str(corporation('SALR'))).to eq('Floats second')
      end

      it 'says nothing about a system' do
        system = game.corporations.find { |c| game.system?(c) }

        expect(game.status_str(system)).to be_nil
      end
    end

    describe 'without the option' do
      let(:optional_rules) { [] }

      it 'leaves the corporations in the usual order, without a note on the cards' do
        expect(game.sorted_corporations).to eq(game.corporations.partition(&:ipoed).then { |started, rest| started.sort + rest })
        expect(game.status_str(corporation('ACL'))).to be_nil
      end

      it 'lets any corporation float regardless of the others' do
        start(corporation('FECR'), 3)

        expect(step.can_buy?(buyer, next_share(corporation('FECR')))).to be(true)
      end
    end
  end
end
