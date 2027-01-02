# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

module Engine
  module Game
    module G18Cuba
      describe Game do
        include G18CubaSpecHelpers

        let(:players) { %w[a b c] }
        let(:game) { Engine::Game::G18Cuba::Game.new(players) }

        # ── Helpers ──────────────────────────────────────────────────────────

        # Advances the phase by calling Phase#next! until the target name is reached.
        # Does NOT trigger train rusting — phase-limit changes are enough for these tests.
        def advance_to_phase(target)
          game.phase.next! until game.phase.name == target
        end

        let(:major) { game.corporations.find { |c| c.type == :major } }
        let(:minor) { game.corporations.find { |c| c.type == :minor } }

        # ─────────────────────────────────────────────────────────────────────
        # Wagon classification — everything else depends on this
        # ─────────────────────────────────────────────────────────────────────

        describe '#wagon?' do
          it 'recognises 1w / 2w / 3w as wagons' do
            %w[1w 2w 3w].each do |name|
              expect(game.wagon?(depot_train(name))).to be(true), "#{name} should be a wagon"
            end
          end

          it 'does not classify regular trains as wagons' do
            %w[2 3 4 2n 3n 4n].each do |name|
              train = depot_train(name)
              next unless train

              expect(game.wagon?(train)).to be(false), "#{name} should not be a wagon"
            end
          end
        end

        describe '#num_wagons / #num_corp_trains' do
          it 'counts wagons and regular trains independently' do
            give_train(major, '2')
            give_train(major, '1w')

            expect(game.num_corp_trains(major)).to eq(1)
            expect(game.num_wagons(major)).to eq(1)
          end

          it 'does not count a wagon as a regular train' do
            give_train(major, '1w')

            expect(game.num_corp_trains(major)).to eq(0)
          end
        end

        describe '#wagon_attachable?' do
          let(:broad_regular) { depot_train('2') }
          let(:four_d) { depot_train('8+').tap { |t| t.variant = '4D' } }
          let(:narrow_train) { depot_train('2n') }
          let(:wagon) { depot_train('1w') }

          it 'allows wagons only on regular broad trains' do
            expect(game.wagon_attachable?(broad_regular)).to be(true)
            expect(game.wagon_attachable?(four_d)).to be(false) # NON_WAGON_TRAINS
            expect(game.wagon_attachable?(narrow_train)).to be(false) # track_type
            expect(game.wagon_attachable?(wagon)).to be(false)
          end
        end

        # ─────────────────────────────────────────────────────────────────────
        # train_limit_overflow / crowded_corps — correct discard axes on phase change
        # ─────────────────────────────────────────────────────────────────────

        describe '#train_limit_overflow' do
          it 'flags trains axis when regular trains exceed the limit' do
            4.times { give_train(major, '2') }
            advance_to_phase('4') # limit drops 4 → 3
            expect(game.train_limit_overflow(major)).to eq(trains: true, wagons: false)
          end

          it 'flags wagons axis when wagons exceed the limit' do
            give_train(major, '2')
            4.times { give_train(major, '1w') }
            advance_to_phase('4') # limit drops 4 → 3
            expect(game.train_limit_overflow(major)).to eq(trains: false, wagons: true)
          end

          it 'flags both axes when both exceed the limit' do
            4.times { give_train(major, '2') }
            4.times { give_train(major, '1w') }
            advance_to_phase('5') # limit drops to 2
            expect(game.train_limit_overflow(major)).to eq(trains: true, wagons: true)
          end

          it 'returns all-false when within limits' do
            give_train(major, '2')
            give_train(major, '1w')
            expect(game.train_limit_overflow(major)).to eq(trains: false, wagons: false)
          end
        end

        describe '#crowded_corps' do
          it 'is empty when no corporation exceeds its limit' do
            give_train(major, '2')
            expect(game.crowded_corps).not_to include(major)
          end

          it 'includes a corporation once its train axis is over the limit' do
            3.times { give_train(major, '2') }
            advance_to_phase('5') # limit 2 → 3 trains crowded
            expect(game.crowded_corps).to include(major)
          end
        end

        # ─────────────────────────────────────────────────────────────────────
        # must_buy_train? is track-type aware (pragmatic bankruptcy rule)
        # ─────────────────────────────────────────────────────────────────────

        describe '#must_buy_train?' do
          it 'is false when the corporation owns a regular train' do
            give_train(major, '2')
            expect(game.must_buy_train?(major)).to be(false)
          end

          it 'is true when the corporation has no trains and depot has matching trains' do
            expect(game.must_buy_train?(major)).to be(true)
          end

          it 'is true for a major when only broad trains remain in the depot' do
            game.depot.trains.select { |t| t.track_type == :narrow }.each do |t|
              game.depot.remove_train(t)
            end
            expect(game.must_buy_train?(major)).to be(true)
          end

          it 'is false for a minor when only broad trains remain in the depot' do
            game.depot.trains.select { |t| t.track_type == :narrow }.each do |t|
              game.depot.remove_train(t)
            end
            expect(game.must_buy_train?(minor)).to be(false)
          end

          it 'is true when the corporation owns only wagons (wagons do not satisfy the obligation)' do
            give_train(major, '1w')
            expect(game.must_buy_train?(major)).to be(true)
          end
        end

        # ─────────────────────────────────────────────────────────────────────
        # names_of_cheapest_variants — plus-train and aged-train filter
        # ─────────────────────────────────────────────────────────────────────

        describe Engine::Game::G18Cuba::Step::BuyTrain do
          # Step only needs @game for these queries; round context is irrelevant.
          let(:step) { described_class.new(game, game.round) }

          it 'excludes the plus variant from the cheapest name (3 not 3+)' do
            three = depot_train('3')
            expect(step.names_of_cheapest_variants(three)).to eq(['3'])
          end

          it 'returns the base name for an unaged 4n' do
            four_n = depot_train('4n')
            expect(step.names_of_cheapest_variants(four_n)).to eq(['4n'])
          end

          it 'returns [train.name] for an aged 4n (variant = 4-1n)' do
            four_n = depot_train('4n')
            four_n.variant = '4-1n'
            expect(step.names_of_cheapest_variants(four_n)).to eq(['4-1n'])
          end

          describe '#spend_minmax' do
            it 'forces face value for a wagon bought from another company (rule VII.12)' do
              wagon = give_train(minor, '1w')
              expect(step.spend_minmax(major, wagon)).to eq([wagon.price, wagon.price])
            end

            it 'leaves a standard train negotiable' do
              train2 = give_train(minor, '2')
              expect(step.spend_minmax(major, train2)).not_to eq([train2.price, train2.price])
            end
          end
        end

        describe Engine::Game::G18Cuba::Depot do
          let(:player) { game.players.first }
          let(:ju) { game.corporation_by_id('JU') }

          def trainless_minor_in_phase_six
            until game.round.is_a?(Engine::Round::Draft)
              step = game.round.active_step
              company = step.companies.first
              next act(Action::Pass) unless step.bids[company].empty?

              price = game.current_entity == player && company.sym == 'C1' ? player.cash - 160 : 0
              act(Action::Bid, company: company, price: price)
            end
            concession = game.company_by_id('M1')
            until game.round.is_a?(Engine::Round::Stock)
              next act(Action::Pass) if game.current_entity != player || concession.owner

              act(Action::Bid, company: concession, price: concession.value)
            end
            act(Action::Par, player, corporation: ju, share_price: game.stock_market.par_prices.find { |p| p.price == 70 })
            city = game.home_token_locations(ju).flat_map { |h| h.tile.cities }.find { |c| c.tokenable?(ju, free: true) }
            act(Action::PlaceToken, city: city, slot: city.get_slot(ju), tokener: ju)
            game.export_train_to_fc! until game.phase.name == '6'
            act(Action::Pass) until game.round.operating? && game.round.active_step.is_a?(G18Cuba::Step::BuyTrain)
          end

          it 'prices the 4n at $260 before the 8+, so the president may sell shares to buy it' do
            trainless_minor_in_phase_six
            expect([ju.cash, player.cash]).to eq([210, 40])
            expect(game.depot.min_depot_price).to eq(260)

            bundle = game.bundles_for_corporation(player, ju).find { |b| b.percent == 20 }
            act(Action::SellShares, player, shares: bundle.shares, share_price: bundle.price_per_share, percent: 20)
            train = game.depot.depot_trains.find { |t| t.name == '4n' }
            act(Action::BuyTrain, ju, train: train, price: 260)

            expect(ju.trains.map(&:name)).to eq(['4n'])
          end
        end

        # ─────────────────────────────────────────────────────────────────────
        # can_buy_train_from_others? — cross-company buys unlock in phase 3 (Rule VII.12)
        # ─────────────────────────────────────────────────────────────────────

        describe '#can_buy_train_from_others?' do
          it 'is false while the can_buy_trains status is absent (phase 2)' do
            expect(game.phase.status).not_to include('can_buy_trains')
            expect(game.can_buy_train_from_others?).to be(false)
          end

          it 'is true once the can_buy_trains status is active (phase 3+)' do
            advance_to_phase('3')
            expect(game.phase.status).to include('can_buy_trains')
            expect(game.can_buy_train_from_others?).to be(true)
          end
        end

        # ─────────────────────────────────────────────────────────────────────
        # DiscardTrain separates wagon and train crowding axes (Rule VII.12)
        # ─────────────────────────────────────────────────────────────────────

        describe Engine::Game::G18Cuba::Step::DiscardTrain do
          let(:step) { described_class.new(game, game.round) }

          it 'offers only regular trains when only the train axis is crowded' do
            4.times { give_train(major, '2') }
            give_train(major, '1w')
            advance_to_phase('4') # limit 3: 4 trains crowded, 1 wagon within limit

            offered = step.trains(major)
            expect(offered.none? { |t| game.wagon?(t) }).to be(true)
            expect(offered.size).to eq(4)
          end

          it 'offers only wagons when only the wagon axis is crowded' do
            give_train(major, '2')
            4.times { give_train(major, '1w') }
            advance_to_phase('4') # limit 3: 4 wagons crowded, 1 train within limit

            offered = step.trains(major)
            expect(offered.all? { |t| game.wagon?(t) }).to be(true)
            expect(offered.size).to eq(4)
          end

          it 'offers both wagons and trains when both axes are crowded' do
            4.times { give_train(major, '2') }
            4.times { give_train(major, '1w') }
            advance_to_phase('5') # limit 2: both axes crowded

            offered = step.trains(major)
            expect(offered.any? { |t| game.wagon?(t) }).to be(true)
            expect(offered.any? { |t| !game.wagon?(t) }).to be(true)
          end
        end

        describe 'player order after a stock round' do
          let(:players) { %w[a b c d e] }

          it 'seats players by cash, ties in the old order' do
            float_major!(game.corporation_by_id('MS'))
            old_order = game.players.dup
            act(Action::Pass) while game.round.is_a?(Round::Stock)

            expect(game.players).to eq(old_order.sort_by.with_index { |player, index| [-player.cash, index] })
          end

          it 'announces the order that applies after the auction, the draft and the stock round' do
            expect(game.next_sr_player_order).to eq(:least_cash)
            game.next_round!
            expect(game.next_sr_player_order).to eq(:after_last_to_act)
            game.next_round!
            expect(game.next_sr_player_order).to eq(:most_cash)
          end
        end

        describe '#clear_graph_for_entity' do
          it 'recomputes the graphs of majors and minors, whichever of them acts' do
            [[minor, major], [major, minor]].each do |acting, other|
              graph = game.graph_for_entity(other)
              hexes = graph.connected_hexes(other)
              game.clear_graph_for_entity(acting)

              expect(graph.connected_hexes(other)).not_to be(hexes)
            end
          end
        end

        describe 'sugar mill in the home city of a major' do
          it 'keeps the second slot of the yellow tile for the major' do
            float_minor!(minor, game.players.first, hex_id: 'B9')
            act(Engine::Action::Pass) until game.current_entity == minor

            home = game.hex_by_id('B9')
            step = game.round.active_step
            tile = step.potential_tiles(minor, home).first
            act(Engine::Action::LayTile, tile: tile, hex: home, rotation: step.legal_tile_rotations(minor, home, tile).first)

            allowed = %w[MS CVC].select { |id| home.tile.cities.first.tokenable?(game.corporation_by_id(id), free: true) }
            expect(allowed).to eq(%w[MS])
          end

          def pass_to_track_step(corporation)
            until game.current_entity == corporation
              step = game.round.active_step
              next act(Engine::Action::Pass) if step.actions(game.current_entity).include?('pass')

              train = step.buyable_trains(minor).find { |t| t.name == '2n' }
              act(Engine::Action::BuyTrain, train: train, price: train.price)
            end
          end

          it 'is closed to the major until the minor has laid its yellow tile' do
            ms = game.corporation_by_id('MS')
            home = game.hex_by_id('B9')
            float_minor!(minor, game.players.first, hex_id: 'B9')
            float_major!(ms)
            pass_to_track_step(ms)

            expect(game.round.active_step.available_hex(ms, home)).to be_nil
            tile = game.tiles.find { |t| t.name == '57' }
            expect { act(Engine::Action::LayTile, tile: tile, hex: home, rotation: 0) }
              .to raise_error(Engine::GameError, 'MS cannot lay a tile in B9')
          end

          it 'is open to the major after the minor has laid its yellow tile' do
            ms = game.corporation_by_id('MS')
            home = game.hex_by_id('B9')
            float_minor!(minor, game.players.first, hex_id: 'B9')
            float_major!(ms)
            pass_to_track_step(minor)
            step = game.round.active_step
            tile = step.potential_tiles(minor, home).first
            act(Engine::Action::LayTile, tile: tile, hex: home, rotation: step.legal_tile_rotations(minor, home, tile).first)
            pass_to_track_step(ms)

            expect(game.round.active_step.available_hex(ms, home)).not_to be_nil
          end
        end

        describe 'FEC' do
          let(:fec) { game.corporation_by_id('FEC') }
          let(:ms) { game.corporation_by_id('MS') }

          before { float_major!(ms) }

          it 'can be founded only from phase 4' do
            expect(game.can_par?(fec, game.current_entity)).to be(false)
            game.export_train_to_fc! until game.phase.name == '4'
            expect(game.can_par?(fec, game.current_entity)).to be(true)
          end

          it 'places its free home station in an empty, unreserved city slot at its first turn' do
            game.export_train_to_fc! until game.phase.name == '4'
            float_major!(fec)
            until game.current_entity == fec
              step = game.round.active_step
              train = step.actions(game.current_entity).include?('buy_train') && ms.trains.empty? &&
                      step.buyable_trains(ms).find { |t| t.track_type == :broad && !game.wagon?(t) }
              train ? act(Engine::Action::BuyTrain, train: train, price: train.price) : act(Engine::Action::Pass)
            end

            step = game.round.active_step
            expect(step).to be_a(Engine::Step::HomeToken)
            hexes = step.pending_token[:hexes]
            expect(hexes).not_to be_empty
            expect(hexes.map(&:id)).not_to include(game.corporation_by_id('CVC').coordinates)

            city = hexes.first.tile.cities.first
            cash = fec.cash
            act(Engine::Action::PlaceToken, fec, city: city, slot: city.get_slot(fec))

            expect(city.tokened_by?(fec)).to be(true)
            expect(fec.cash).to eq(cash)
          end
        end
      end
    end
  end
end
