# frozen_string_literal: true

require_relative '../g_1817/game'
require_relative 'meta'
require_relative 'map'
require_relative 'entities'
require_relative '../stubs_are_restricted'

module Engine
  module Game
    module G18USA
      class Game < G1817::Game
        include_meta(G18USA::Meta)
        include G18USA::Entities
        include G18USA::Map
        include StubsAreRestricted

        attr_accessor :pending_rusting_event, :p8_hexes
        attr_reader :jump_graph, :subsidies_by_hex, :recently_floated, :plain_yellow_city_tiles, :plain_green_city_tiles,
                    :mexico_hexes

        CURRENCY_FORMAT_STR = '$%s'

        BANK_CASH = :unlimited

        CERT_LIMIT = { 2 => 32, 3 => 21, 4 => 16, 5 => 16, 6 => 13, 7 => 11 }.freeze

        STARTING_CASH = { 2 => 630, 3 => 420, 4 => 315, 5 => 300, 6 => 250, 7 => 225 }.freeze

        CAPITALIZATION = :incremental

        MUST_SELL_IN_BLOCKS = false

        OBSOLETE_TRAINS_COUNT_FOR_LIMIT = false

        TILE_UPGRADES_MUST_USE_MAX_EXITS = %i[cities track].freeze

        MARKET = [
          %w[0l 0a 0a 0a 42 44 46 48 50p 53s 56p 59p 62p 66p 70p 74s 78p 82p 86p 90p 95p 100p 105p 110p 115p 120s 127p 135p 142p
             150p 157p 165p 172p 180p 190p 200p 210 220 230 240 250 260 270 285 300 315 330 345 360 375 390 405 420 440 460 480
             500 520 540 560 580 600 625 650 675 700 725 750 775 800],
           ].freeze

        MARKET_TEXT = Base::MARKET_TEXT.merge(
           safe_par: 'Minimum Price for a 2($53), 5($74) and 10($120) share '\
                     'corporation taking maximum loans to ensure it avoids acquisition',
           acquisition: 'Acquisition (Dividends needed to move right: $20: ➤, $40: ➤➤, $60: ➤➤➤, $80: ➤➤➤➤)'
         ).freeze

        PHASES = [
          {
            name: '2',
            train_limit: 4,
            tiles: [:yellow],
            operating_rounds: 2,
            corporation_sizes: [2],
          },
          {
            name: '2+',
            on: '2+',
            train_limit: 4,
            tiles: [:yellow],
            operating_rounds: 2,
            corporation_sizes: [2],
          },
          {
            name: '3',
            on: '3',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
            corporation_sizes: [2, 5],
          },
          {
            name: '3+',
            on: '3+',
            train_limit: 4,
            tiles: %i[yellow green],
            operating_rounds: 2,
            corporation_sizes: [2, 5],
          },
          {
            name: '4',
            on: '4',
            train_limit: 3,
            tiles: %i[yellow green],
            operating_rounds: 2,
            corporation_sizes: [5],
          },
          {
            name: '4+',
            on: '4+',
            train_limit: 3,
            tiles: %i[yellow green],
            operating_rounds: 2,
            corporation_sizes: [5],
          },
          {
            name: '5',
            on: '5',
            train_limit: 3,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            corporation_sizes: [5, 10],
            status: %w[increased_oil],
          },
          {
            name: '6',
            on: '6',
            train_limit: 2,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            corporation_sizes: [10],
          },
          {
            name: '7',
            on: '7',
            train_limit: 2,
            tiles: %i[yellow green brown gray],
            operating_rounds: 2,
            corporation_sizes: [10],
          },
          {
            name: '8',
            on: '8',
            train_limit: 2,
            tiles: %i[yellow green brown gray],
            status: %w[no_new_shorts],
            operating_rounds: 2,
            corporation_sizes: [10],
          },
        ].freeze

        def game_phases
          phases = self.class::PHASES
          return phases unless @optional_rules.include?(:seventeen_trains)

          phases.reject { |p| %w[3+ 4+].include?(p[:name]) }
        end

        # Trying to do {static literal}.merge(super.static_literal) so that the capitalization shows up first.
        STATUS_TEXT = {
          'increased_oil' => [
            'Oil value increased',
            'Oil worth $20 for the remainder of the game',
          ],
        }.merge(G1817::Game::STATUS_TEXT)

        TRAINS = [{ name: '2', distance: 2, price: 100, rusts_on: '4', num: 'unlimited' },
                  { name: '2+', distance: 2, price: 100, obsolete_on: '4', num: 5 },
                  { name: '3', distance: 3, price: 250, rusts_on: '6', num: 12 },
                  { name: '3+', distance: 3, price: 250, obsolete_on: '6', num: 2 },
                  { name: '4', distance: 4, price: 400, rusts_on: '8', num: 8 },
                  { name: '4+', distance: 4, price: 400, obsolete_on: '8', num: 1 },
                  { name: '5', distance: 5, price: 600, num: 6 },
                  { name: '6', distance: 6, price: 750, num: 5 },
                  { name: '7', distance: 7, price: 900, num: 3 },
                  {
                    name: '8',
                    distance: 8,
                    price: 1100,
                    num: 'unlimited',
                    events: [{ 'type' => 'signal_end_game' }],
                  },
                  { name: 'P', distance: 0, price: 200, available_on: '5', num: 'unlimited' }].freeze

        def game_trains
          return seventeen_trains if @optional_rules.include?(:seventeen_trains)

          self.class::TRAINS
        end

        def seventeen_trains
          G1817::Game::TRAINS.dup + [{ name: 'P', distance: 0, price: 200, available_on: '5', num: 20 }]
        end

        # Does not include guaranteed metropolis New York City
        POTENTIAL_METROPOLIS_HEX_IDS = %w[D20 E11 G3 H14 H22 I19].freeze

        def potential_metropolis_hexes
          @potential_metropolis_hexes ||= POTENTIAL_METROPOLIS_HEX_IDS.map { |hex_id| @hexes.find { |h| h.id == hex_id } }
        end

        EXTENDED_MAX_LOAN = 60
        EXTENDED_LOANS_PER_INCREMENT = 6

        def river_hex?(hex)
          RIVER_HEXES.include?(hex.id)
        end

        ASSIGNMENT_TOKENS = {
          'bridge' => '/icons/1817/bridge_token.svg',
        }.freeze

        SEED_MONEY = nil

        def active_metropolis_hexes
          @active_metropolis_hexes ||= [@hexes.find { |h| h.id == 'D28' }]
        end

        def metro_new_orleans
          @metro_new_orleans ||= false
        end

        def metro_denver
          @metro_denver ||= false
        end

        def loans_per_increment(increment)
          return 4 if @players.size >= 5 && increment == min_loan
          return 6 if @players.size >= 5

          super
        end

        def max_loan
          return 60 if @players.size >= 5

          super
        end

        def tile_by_name(name)
          @tiles.find { |t| t.name == name }
        end

        def setup_preround
          randomize_privates
        end

        def setup
          @rhq_tile = tile_by_name('X23')
          @yellow_plain_tiles ||= @all_tiles.select { |t| YELLOW_PLAIN_TRACK_TILES.include?(t.name) }
          @green_plain_tiles ||= @all_tiles.select { |t| GREEN_PLAIN_TRACK_TILES.include?(t.name) }
          @brown_plain_tiles ||= @all_tiles.select { |t| BROWN_PLAIN_TRACK_TILES.include?(t.name) }
          @gray_plain_tiles ||= @all_tiles.select { |t| GRAY_PLAIN_TRACK_TILES.include?(t.name) }
          @plain_yellow_city_tiles ||= @all_tiles.select { |t| PLAIN_YELLOW_CITY_TILES.include?(t.name) }
          @plain_green_city_tiles ||= @all_tiles.select { |t| PLAIN_GREEN_CITY_TILES.include?(t.name) }
          @plain_brown_city_tiles ||= @all_tiles.select { |t| PLAIN_BROWN_CITY_TILES.include?(t.name) }

          @brown_ny_tile ||= tile_by_name('X16')
          @brown_dfw_tile ||= tile_by_name('X14')
          @brown_la_tile ||= tile_by_name('X15')
          @brown_cl_tile ||= tile_by_name('X13')
          @brown_b_tile ||= tile_by_name('593')

          setup_company_tiles

          @jump_graph = Graph.new(self, no_blocking: true)

          @recently_floated = []

          @mexico_hexes = MEXICO_HEXES.map { |h| hex_by_id(h) }
          metro_hexes = METROPOLIS_HEXES.sort_by { rand }.take(3)
          metro_hexes.each { |metro_hex| convert_potential_metro(hex_by_id(metro_hex)) }
          remove_unused_metropolis_tiles if company_by_id('P10').closed?

          @p8_hexes = []

          setup_train_roster

          @subsidies = SUBSIDIES.dup
          setup_resource_subsidy
          randomize_subsidies
        end

        def setup_company_tiles
          @neutral = Corporation.new(
            sym: 'N',
            name: 'Neutral',
            logo: 'minus_ten',
            simple_logo: 'minus_ten',
            tokens: [],
          )
          @neutral.owner = @bank

          # Add neutral tokens to both the tile display and the actual tile
          COMPANY_TOWN_TILES.each do |ct_name|
            [@tiles, @all_tiles].each do |tile_set|
              token = Token.new(@neutral, price: 0, type: :neutral)
              @neutral.tokens << token
              tile = tile_set.find { |t| t.name == ct_name }
              tile.cities.first.place_token(@neutral, token, check_tokenable: false)
            end
          end
        end

        def setup_train_roster
          return if @optional_rules.include?(:seventeen_trains)
          return if @players.size >= 5

          to_remove = %w[2+ 4 5 6]
          @depot.trains.dup.reverse_each do |train|
            next unless train.name == to_remove.last

            @depot.forget_train(train)
            to_remove.pop
          end
        end

        def price_movement_chart
          [
            ['Action', 'Share Price Change'],
            ['Dividend 0 or withheld', '1 ←'],
            ['Dividend < 50% of share price', 'none'],
            ['Dividend ≥ 50% of share price', '1 →'],
            ['Dividend ≥ share price', '2 →'],
            ['Dividend ≥ 150% of share price', '3 →'],
            ['Dividend ≥ 200% of share price', '4 →'],
            ['5 or 10-share Corporation sold out at end of SR', '1 →'],
            ['Per share in market at end of SR', '1 ←'],
            ['Per loan taken', '2 ←'],
            ['Per loan repaid', '2 →'],
          ]
        end

        METROPOLIS_TILE_FOR_HEX = {
          'H14' => ['X03', 0],
          'E11' => ['X04s', 0],
          'G3' => ['X05', 3],
          'D20' => ['X02', 1],
          'I19' => ['X06', 0],
          'H22' => ['X01', 0],
        }.freeze

        # Convert a potential metro hex to a metro hex
        def convert_potential_metro(hex)
          active_metropolis_hexes << hex

          tile_name, rotation = METROPOLIS_TILE_FOR_HEX[hex.id]
          hex.lay(@tiles.find { |t| t.name == tile_name }.rotate!(rotation))

          case hex.id
          when 'E11' then @metro_denver = true
          when 'I19' then @metro_new_orleans = true
          end

          @graph.clear
        end

        def remove_unused_metropolis_tiles
          (potential_metropolis_hexes - active_metropolis_hexes).each do |hex|
            tile_name, = METROPOLIS_TILE_FOR_HEX[hex.id]
            starting_tile = @tiles.find { |t| t.name == tile_name }
            @all_tiles.each { |tile| tile.hide if tile.label == starting_tile.label }
          end
        end

        def randomize_privates
          always_in = %w[P1 P2 P3 P4]
          always_in << 'P10' if @players.size >= 5
          num_kept = { 30 => 1, 40 => 2, 60 => 3, 80 => 2, 90 => 2, 120 => 1 }

          to_remove = @companies.reject { |c| always_in.include?(c.id) }.group_by(&:value).flat_map do |val, companies|
            companies.sort_by { rand }.take(companies.size - num_kept[val])
          end

          @log << "Removing #{to_remove.map(&:name).join(', ')}"
          to_remove.each(&:close!)
        end

        def setup_resource_subsidy
          subsidy = @subsidies.find { |s| s[:id] == 'S16' }
          ability = subsidy[:abilities][0].dup
          subsidy[:abilities][0] = ability

          resources = []
          if company_by_id('P24').closed?
            ability[:hexes] += ORE_HEXES
            ability[:tiles] << RESOURCE_LABELS[:ore]
            ability[:discount] = 15
            resources << 'ore'
          end
          if company_by_id('P12').closed?
            ability[:hexes] += OIL_HEXES
            ability[:tiles] << RESOURCE_LABELS[:oil]
            resources << 'oil'
          end
          if company_by_id('P18').closed? || company_by_id('P28').closed?
            ability[:hexes] += COAL_HEXES
            ability[:tiles] << RESOURCE_LABELS[:coal]
            ability[:discount] = 15
            resources << 'coal'
          end
          resources << 'NO RESOURCES' if resources.empty?

          subsidy[:desc] =
            "The corporation can place its choice of one of the following resources: #{resources.join(', ')}. " \
            'Placing a track and the resource token from the Resource Subsidy is a free extra ' \
            'track lay in addition to the normal track placements.'

          @resource_subsidy_resources = resources.join(', ')
        end

        def randomize_subsidies
          shuffled = @subsidies.sort_by { rand }
          randomized_subsidies = shuffled.take(SUBSIDIZED_HEXES.size)
          excluded = shuffled.drop(SUBSIDIZED_HEXES.size)
          @log << "Resource subsidy includes #{@resource_subsidy_resources}" unless excluded.any? { |s| s[:id] == 'S16' }
          @log << "Removing: #{excluded.map { |s| s[:name] }.join(', ')}" unless excluded.empty?
          @subsidies_by_hex = {}
          SUBSIDIZED_HEXES.zip(randomized_subsidies).each do |hex_id, subsidy|
            hex = hex_by_id(hex_id)
            @subsidies_by_hex[hex_id] = subsidy
            hex.tile.icons.reject! { |icon| icon.name == 'coins' }
            hex.tile.icons << Engine::Part::Icon.new("18_usa/#{subsidy[:icon]}")
          end
        end

        def home_hex_for(entity)
          return nil unless entity.corporation?

          entity.tokens.first.hex
        end

        def free_home_brown_upgrade?(entity, hex)
          phase_5_or_later? && home_hex_for(entity) == hex && !entity.operated? &&
            %i[white yellow green].include?(hex.tile.color)
        end

        def phase_5_or_later?
          @phase.tiles.include?(:brown)
        end

        TRACK_ENGINEER_TILE_LAYS = [ # Three lays with one being an upgrade, second tile costs 20, third tile free
          { lay: true, upgrade: true },
          { lay: true, upgrade: :not_if_upgraded, cost: 20, cannot_reuse_same_hex: true },
          { lay: true, upgrade: :not_if_upgraded, cost: 0, cannot_reuse_same_hex: true },
        ].freeze

        def tile_lays(entity)
          return TRACK_ENGINEER_TILE_LAYS if entity.companies.include?(company_by_id('P7'))

          super
        end

        def tile_resources(tile)
          @tile_resources ||= {}
          cached = @tile_resources[tile]
          return cached if cached

          @tile_resources[tile] =
            if tile.color == :white
              icons = tile.icons.map(&:name)
              RESOURCE_ICONS.select { |_resource, icon| icons.include?(icon) }.keys
            elsif (label = tile.label&.to_s)
              RESOURCE_LABELS.select { |_resource, text| label.include?(text) }.keys
            else
              []
            end
        end

        def resource_tile?(tile)
          !tile_resources(tile).empty?
        end

        def resource_abilities_for_hex(hex, resource, selected_companies)
          selected_companies.flat_map { |c| abilities(c, :tile_lay) }.compact.select do |ability|
            ability.hexes.include?(hex.id) && ability.tiles.include?(RESOURCE_LABELS[resource])
          end
        end

        def abilities_to_lay_resource_tile(hex, tile, selected_companies)
          # Prioritize single resource type abilities
          resource_abilities = {}
          tile_resources(tile).each do |r|
            resource_abilities[r] = resource_abilities_for_hex(hex, r, selected_companies).sort_by do |a|
              [a.tiles.size, a.owner.id]
            end
          end
          return resource_abilities.transform_values(&:first) if resource_abilities.one?

          # Filter out duplicates
          resource_ability_values = resource_abilities.values
          dups = resource_ability_values[0].intersection(resource_ability_values[1])
          resource_abilities.transform_values! { |v| (v - dups)&.first }
          resource_abilities.transform_values { |v| v || dups.shift }
        end

        def consume_abilities_to_lay_resource_tile(hex, tile, selected_companies)
          return if ORE20_TILES.include?(tile.name)

          abilities_to_lay_resource_tile(hex, tile, selected_companies).each do |resource, ability|
            raise GameError, "Must have #{resource} resource to lay tile" unless ability

            @log << "#{ability.owner.name} contributes the #{resource} resource"
            ability.use!
            next if !ability.count&.zero? || !ability.closed_when_used_up

            company = ability.owner
            @log << "#{company.name} closes"
            company.close!
          end
        end

        def can_lay_resource_tile?(from, to, selected_companies)
          return false if selected_companies.empty?

          from_resources = tile_resources(from)
          return false unless tile_resources(to).all? { |r| from_resources.include?(r) }

          abilities_to_lay_resource_tile(from.hex, to, selected_companies).all? { |_k, v| v }
        end

        #
        # Aggressively allows upgrading to brown tiles; the rules depend on who is laying and the current phase
        # so the track step will need to clamp down on this
        #
        # Get the currently possible upgrades for a tile
        # from: Tile - Tile to upgrade from
        # to: Tile - Tile to upgrade to
        # special - ???
        def upgrades_to?(from, to, _special = false, selected_company: nil)
          # Resource tiles
          return @phase.tiles.include?(:green) && ore_upgrade?(from, to) if ORE20_TILES.include?(to.name)
          if to.color == :yellow && resource_tile?(to)
            return from.color == :white && can_lay_resource_tile?(from, to, @round.current_entity.companies)
          end

          # Workaround to allow Denver tile orientation to change after placement
          return to.name == 'X04' if from.name == 'X04s'

          super
        end

        def ore_upgrade?(from, to)
          ORE10_TILES.include?(from.name) && ORE20_TILES.include?(to.name) && upgrades_to_correct_label?(from, to)
        end

        def upgrades_to_correct_label?(from, to)
          case from.hex.name
          when 'D24'
            return true if to.name == 'X13'
            return false if to.color == :brown
          end

          return %w[X01 X02 X04 X06].include?(from.name) if to.name == '592'

          super
        end

        def upgrades_to_correct_color?(from, to, selected_company: nil)
          return true if self.class::SPECIAL_TILES.include?(to.name)

          if phase_5_or_later?
            # Non-track upgrades
            return Engine::Tile::COLORS.index(to.color) > Engine::Tile::COLORS.index(from.color) if from.cities.empty?

            # City upgrades
            entity = selected_company&.owner || @round.current_entity
            return true if to.color == :brown && free_home_brown_upgrade?(entity, from.hex)
            return to.color == :green if from.color == :white
          end

          super
        end

        def upgrade_cost(tile, hex, entity, spender)
          entity = entity.owner if !entity.corporation? && entity.owner&.corporation?

          if hex.tile.color == :yellow && resource_tile?(hex.tile)
            ability =
              abilities_to_lay_resource_tile(hex, hex.tile, entity.companies).values.flatten.compact.find do |a|
                a.discount.positive?
              end
          end

          ability ||= entity.all_abilities.find { |a| a.type == :tile_discount && a.terrain && tile.terrain.include?(a.terrain) }

          upgrade_cost = tile.upgrades.sum(&:cost)
          return upgrade_cost if upgrade_cost.zero? || !ability

          log_cost_discount(spender, ability, ability.discount)
          upgrade_cost - ability.discount
        end

        def owns_p15?(entity)
          entity.companies.find { |c| c.id == 'P15' }
        end

        def owns_gnr?(entity)
          entity.companies.find { |c| c.id == 'P17' }
        end

        def p6_offboard_revenue
          @p6_offboard_revenue ||= 'yellow_30|green_40|brown_50|gray_80'
        end

        def maximum_loans(entity)
          super + (owns_p15?(entity) ? 1 : 0)
        end

        def loan_taken_stock_market_movement(entity)
          @stock_market.move_left(entity)
          @stock_market.move_left(entity)
        end

        def loan_payoff_stock_market_movement(entity)
          @stock_market.move_right(entity)
          @stock_market.move_right(entity)
        end

        def interest_owed(entity)
          owed = super
          owed += (5 - interest_rate) if owed.positive? && owns_p15?(entity)
          owed
        end

        OFFBOARD_VALUES = [[20, 30, 40, 50], [20, 30, 40, 60], [20, 30, 50, 60], [20, 30, 50, 60], [20, 30, 60, 90],
                           [20, 40, 50, 80], [30, 40, 40, 50], [30, 40, 50, 60], [30, 50, 60, 80], [30, 50, 60, 80],
                           [40, 50, 40, 40]].freeze

        def optional_hexes
          offboard = OFFBOARD_VALUES.sort_by { rand }
          game_hexes.merge(
          {
            red: {
              ['A15'] => "town=revenue:yellow_#{offboard[3][0]}|green_#{offboard[3][1]}|brown_#{offboard[3][2]}"\
                         "|gray_#{offboard[3][3]};path=a:0,b:_0;path=a:5,b:_0",
              ['A27'] => "offboard=revenue:yellow_#{offboard[0][0]}|green_#{offboard[0][1]}"\
                         "|brown_#{offboard[0][2]}|gray_#{offboard[0][3]};"\
                         'path=a:5,b:_0;path=a:0,b:_0',
              ['B2'] => "town=revenue:yellow_#{offboard[4][0]}|green_#{offboard[4][1]}|brown_#{offboard[4][2]}"\
                        "|gray_#{offboard[4][3]};path=a:4,b:_0;path=a:5,b:_0",
              ['E1'] => "town=revenue:yellow_#{offboard[6][0]}|green_#{offboard[6][1]}|brown_#{offboard[6][2]}"\
                        "|gray_#{offboard[6][3]};path=a:4,b:_0;path=a:5,b:_0;path=a:3,b:_0",
              ['I5'] => "offboard=revenue:yellow_#{offboard[2][0]}|green_#{offboard[2][1]}|brown_#{offboard[2][2]}"\
                        "|gray_#{offboard[2][3]},groups:Mexico,hide:1;path=a:2,b:_0;path=a:3,b:_0;border=edge:4",
              %w[I7
                 I9] => "offboard=revenue:yellow_#{offboard[2][0]}|green_#{offboard[2][1]}|brown_#{offboard[2][2]}"\
                        "|gray_#{offboard[2][3]},groups:Mexico,hide:1;path=a:2,b:_0;path=a:3,b:_0;border=edge:4;border=edge:1",
              ['I11'] => "offboard=revenue:yellow_#{offboard[2][0]}|green_#{offboard[2][1]}|brown_#{offboard[2][2]}"\
                         "|gray_#{offboard[2][3]},groups:Mexico;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;border=edge:1;"\
                         'border=edge:5',
              ['J12'] => "offboard=revenue:yellow_#{offboard[2][0]}|green_#{offboard[2][1]}|brown_#{offboard[2][2]}"\
                         "|gray_#{offboard[2][3]},groups:Mexico,hide:1;path=a:3,b:_0;path=a:4,b:_0;border=edge:2;border=edge:5",
              ['J20'] => "offboard=revenue:yellow_#{offboard[1][0]}|green_#{offboard[1][1]}|brown_#{offboard[1][2]}"\
                         "|gray_#{offboard[1][3]};path=a:2,b:_0",
              ['J24'] => "town=revenue:yellow_#{offboard[5][0]}|green_#{offboard[5][1]}|brown_#{offboard[5][2]}"\
                         "|gray_#{offboard[5][3]};path=a:2,b:_0;path=a:3,b:_0",
              ['K13'] => "offboard=revenue:yellow_#{offboard[2][0]}|green_#{offboard[2][1]}|brown_#{offboard[2][2]}"\
                         "|gray_#{offboard[2][3]},groups:Mexico,hide:1;path=a:3,b:_0;border=edge:2",
            },
          }
        )
        end

        def timeline
          return super if @optional_rules.include?(:seventeen_trains)

          @timeline = [
            'End of SR 1: All unused subsidies are removed from the map',
            'End of OR 1.1: All unsold 2 trains are exported.',
            'End of OR 1.2: All unsold 2+ trains are exported.',
            'End of OR 2.1: No trains are exported',
            'End of OR 2.2: All unsold 3 trains are exported',
            'End of each subsequent OR: The next available train is exported',
            '*Exported trains are removed from the game and can trigger phase changes as if purchased',
          ].freeze
        end

        def remove_subsidies
          @log << 'All unused subsidies are removed from the game'
          @subsidies_by_hex = {}
          SUBSIDIZED_HEXES.each do |hex_id|
            hex = hex_by_id(hex_id)
            hex.tile.icons.reject! { |icon| icon.name.include?('subsidy') }
          end
        end

        def export_train
          return or_round_finished if @optional_rules.include?(:seventeen_trains)

          @recently_floated = []
          turn = "#{@turn}.#{@round.round_num}"
          case turn
          when '1.1'
            @depot.export_all!('2')
          when '1.2'
            @depot.export_all!('2+')
            @phase.next! unless @phase.tiles.include?(:green)
          when '2.2'
            @depot.export_all!('3')
          else
            @depot.export! unless turn == '2.1'
          end
        end

        def stock_round
          close_bank_shorts
          @interest_fixed = nil

          G18USA::Round::Stock.new(self, [
            G18USA::Step::DiscardTrain,
            G18USA::Step::DenverTrack,
            G18USA::Step::HomeToken,
            G18USA::Step::BuySellParShares,
          ])
        end

        def new_auction_round
          Engine::Round::Auction.new(self, [
            G18USA::Step::SelectionAuction,
          ])
        end

        def operating_round(round_num)
          @interest_fixed = nil
          @interest_fixed = interest_rate
          # Revaluate if private companies are owned by corps with trains
          @companies.each do |company|
            next unless company.owner

            abilities(company, :revenue_change, time: 'has_train') do |ability|
              company.revenue = company.owner.trains.any? ? ability.revenue : 0
            end
          end

          G18USA::Round::Operating.new(self, [
            G1817::Step::Bankrupt,
            G1817::Step::CashCrisis,
            G18USA::Step::ObsoleteTrain,
            G18USA::Step::Loan,
            G18USA::Step::DiscardTrain,
            G18USA::Step::SpecialTrack,
            G18USA::Step::SpecialToken,
            G18USA::Step::SpecialBuyTrain,
            G18USA::Step::Assign,
            G18USA::Step::DenverTrack,
            G18USA::Step::Track,
            G18USA::Step::Token,
            G18USA::Step::BuyPullman,
            G18USA::Step::Route,
            G18USA::Step::Dividend,
            G18USA::Step::BuyTrain,
          ], round_num: round_num)
        end

        def crowded_corps
          @crowded_corps ||= super | corporations.select { |c| c.trains.count { |t| pullman_train?(t) } > 1 }
        end

        def next_round!
          clear_interest_paid
          @round =
            case @round
            when Engine::Round::Stock
              @operating_rounds = @final_operating_rounds || @phase.operating_rounds
              remove_subsidies if @turn == 1 && @round.round_num == 1
              reorder_players
              new_operating_round
            when Engine::Round::Operating
              # Store the share price of each corp to determine if they can be acted upon in the AR
              @stock_prices_start_merger = @corporations.to_h { |corp| [corp, corp.share_price] }
              @log << "-- #{round_description('Merger and Conversion', @round.round_num)} --"
              G1817::Round::Merger.new(self, [
                G18USA::Step::ReduceTokens,
                G18USA::Step::DiscardTrain,
                G1817::Step::PostConversion,
                G18USA::Step::PostConversionLoans,
                G18USA::Step::Conversion,
              ], round_num: @round.round_num)
            when G1817::Round::Merger
              @log << "-- #{round_description('Acquisition', @round.round_num)} --"
              G1817::Round::Acquisition.new(self, [
                G18USA::Step::ReduceTokens,
                G1817::Step::Bankrupt,
                G1817::Step::CashCrisis,
                G18USA::Step::DiscardTrain,
                G18USA::Step::Acquire,
              ], round_num: @round.round_num)
            when G1817::Round::Acquisition
              if @round.round_num < @operating_rounds
                new_operating_round(@round.round_num + 1)
              else
                @turn += 1
                or_set_finished
                new_stock_round
              end
            when init_round.class
              reorder_players
              new_stock_round
            end
        end

        GNR_FULL_BONUS = 60
        GNR_FULL_BONUS_HEXES = %w[B2 B8 B14 D20].freeze
        GNR_HALF_BONUS = 30
        GNR_HALF_BONUS_HEXES = %w[B8 B14].freeze

        def revenue_for(route, stops)
          # reject repeated resource or rural hexes
          duplicate_resource = false
          duplicate_rural = false
          seen_hexes = {}
          ordered_hexes = route.ordered_hexes
          hex_index = 0
          while hex_index < ordered_hexes.size
            hex = ordered_hexes[hex_index]
            if seen_hexes[hex]
              duplicate_resource = true if resource_tile?(hex.tile)
              duplicate_rural = true if RURAL_TILES.include?(hex.tile.name)
            else
              seen_hexes[hex] = true
            end
            hex_index += 1
          end
          raise GameError, 'Cannot pass through resource tiles more than once' if duplicate_resource
          raise GameError, 'Cannot pass through Rural Junction tiles more than once' if duplicate_rural

          mexico_routes = 0
          routes = route.routes
          route_index = 0
          while route_index < routes.size
            r = routes[route_index]
            r_stops = r == route ? stops : r.stops
            stop_index = 0
            mexico = false
            while stop_index < r_stops.size
              if MEXICO_HEXES.include?(r_stops[stop_index].hex.id)
                mexico = true
                break
              end
              stop_index += 1
            end
            mexico_routes += 1 if mexico
            route_index += 1
          end
          raise GameError, 'No more than two trains can run to Mexico' if mexico_routes > 2

          stop_hexes = []
          stop_hex_set = {}
          stop_index = 0
          while stop_index < stops.size
            hex = stops[stop_index].hex
            stop_hexes << hex
            stop_hex_set[hex] = true
            stop_index += 1
          end

          revenue = super
          corporation = route.train.owner

          company_tile = nil
          hex_index = 0
          while hex_index < stop_hexes.size
            hex = stop_hexes[hex_index]
            if COMPANY_TOWN_TILES.include?(hex.tile.name)
              company_tile = hex.tile
              break
            end
            hex_index += 1
          end
          revenue -= 10 if company_tile && !company_tile.cities.first.tokened_by?(corporation)

          all_hexes = route.all_hexes
          hex_index = 0
          while hex_index < all_hexes.size
            hex = all_hexes[hex_index]
            unless stop_hex_set[hex]
              tile = hex.tile
              unless tile.color == :white
                resources = tile_resources(tile)
                unless resources.empty?
                  resource_revenue = 0
                  resource_revenue += 10 if resources.include?(:coal)
                  resource_revenue += ORE20_TILES.include?(tile.name) ? 20 : 10 if resources.include?(:ore)
                  resource_revenue += phase_5_or_later? ? 20 : 10 if resources.include?(:oil)
                  revenue += resource_revenue
                end
              end
            end
            hex_index += 1
          end

          pullman_assigned = false
          upgrades = @round.train_upgrade_assignments[route.train]
          if upgrades
            upgrade_index = 0
            while upgrade_index < upgrades.size
              if upgrades[upgrade_index][:id] == 'P'
                pullman_assigned = true
                break
              end
              upgrade_index += 1
            end
          end
          if pullman_assigned
            pullman_stops = 0
            stop_index = 0
            while stop_index < stops.size
              pullman_stops += 1 unless RURAL_TILES.include?(stops[stop_index].tile.name)
              stop_index += 1
            end
            revenue += 20 * pullman_stops
          end

          has_plus_ten = false
          has_plus_ten_twenty = false
          hex_index = 0
          while hex_index < stop_hexes.size
            icons = stop_hexes[hex_index].tile.icons
            icon_index = 0
            while icon_index < icons.size
              name = icons[icon_index].name
              has_plus_ten = true if name == 'plus_ten'
              has_plus_ten_twenty = true if name == 'plus_ten_twenty'
              icon_index += 1
            end
            hex_index += 1
          end
          revenue += 10 if has_plus_ten
          revenue += phase_5_or_later? ? 20 : 10 if has_plus_ten_twenty

          if company_by_id('P8').owner == corporation
            hex_index = 0
            while hex_index < stop_hexes.size
              if @p8_hexes.include?(stop_hexes[hex_index])
                revenue += 10
                break
              end
              hex_index += 1
            end
          end

          revenue += gnr_revenue(stops) if gnr_route?(route, stops)

          revenue
        end

        def gnr_route?(route, stops)
          return false if !owns_gnr?(route.train.owner) || gnr_revenue(stops).zero?

          route.routes.max_by { |r| gnr_revenue(r == route ? stops : r.stops) } == route
        end

        def gnr_revenue(stops)
          revenue = 0
          stop_hex_ids = stops.map { |stop| stop.hex.id }

          if (GNR_FULL_BONUS_HEXES - stop_hex_ids).empty?
            revenue = GNR_FULL_BONUS
          elsif (GNR_HALF_BONUS_HEXES - stop_hex_ids).empty?
            revenue = GNR_HALF_BONUS
          end

          revenue
        end

        def revenue_str(route)
          stop_hexes = route.stops.map(&:hex)
          str = route.hexes.map { |h| stop_hexes.include?(h) ? h&.name : "(#{h&.name})" }.join('-')
          str += ' + GNR Bonus' if gnr_route?(route, route.stops)

          str
        end

        def compute_stops(route)
          stops = super
          if @round.train_upgrade_assignments[route.train]&.any? { |upgrade| upgrade[:id] == '/' }
            skipped = skipped_stop(route, stops)
            stops.reject! { |stop| stop == skipped } if skipped
          end
          stops
        end

        def skipped_stop(route, stops)
          return nil if stops.size <= 2

          # Blocked stop is highest priority as it may stop route from being legal
          corporation = route.train.owner
          t = tokened_out_stop(corporation, stops)
          return t if t

          counted_stops = stops.select { |stop| stop&.visit_cost&.positive? }

          # Skipping is optional - if we are using STRICTLY fewer stops than distance (jumping adds 1) we don't need to skip
          return nil if counted_stops.size < route.train.distance

          # Count how many of our tokens are on the route; if only one we cannot skip that one.
          tokened_stops = counted_stops.select { |stop| stop.tokened_by?(route.train.owner) }
          counted_stops.delete(tokened_stops.first) if tokened_stops.one?

          # Find the lowest revenue stop that can be skipped
          counted_stops.max_by { |stop| revenue_for(route, stops.reject { |s| s == stop }) }
        end

        def check_distance(route, visits)
          super
          raise GameError, 'Train cannot start or end on a rural junction' if
              RURAL_TILES.intersect?([visits.first.tile.name, visits.last.tile.name])
        end

        def check_connected(route, corporation)
          return super unless @round.train_upgrade_assignments[route.train]&.any? { |upgrade| upgrade[:id] == '/' }

          visits = route.visited_stops
          blocked = nil

          if visits.size > 2
            visits[1..-2].each do |node|
              next if !node.city? || !node.blocks?(corporation)
              raise GameError, 'Route can only bypass one tokened-out city' if blocked

              blocked = node
            end
          end

          # no need to check whether tokened out because of the above
          super(route, nil)
        end

        def tokened_out_stop(corporation, stops)
          stops[1..-2].find { |node| node.city? && node.blocks?(corporation) }
        end

        def pullmans_available?
          # Pullmans are available in phase 5, using the availability of brown track as an easy signal of this
          phase_5_or_later?
        end

        def route_trains(entity)
          entity.runnable_trains.reject { |t| pullman_train?(t) }
        end

        def pullman_train?(train)
          train.name == 'P'
        end

        def rust_trains!(train, entity)
          return super unless p13_can_save_rusting_train?(train)

          @pending_rusting_event = { train: train, entity: entity }
        end

        def p13_can_save_rusting_train?(purchased_train)
          !@pending_rusting_event &&
            (owner = company_by_id('P13')&.owner) &&
            owner.corporation? &&
            owner.trains.any? { |t| rust?(t, purchased_train) }
        end

        def float_corporation(corporation)
          @recently_floated << corporation

          super
        end

        def add_subsidy(corporation, hex)
          return unless (subsidy = @subsidies_by_hex.delete(hex.coordinates))

          @log << "#{corporation.name} receives the #{subsidy[:name]}" unless subsidy[:name] == 'No Subsidy'
          hex.tile.icons.reject! { |icon| icon.name.include?('subsidy') }
          subsidy_company = create_company_from_subsidy(subsidy)
          assign_boomtown_subsidy(hex, corporation) if subsidy_company.id == 'S8'
          subsidy_company.owner = corporation
          corporation.companies << subsidy_company
        end

        def create_company_from_subsidy(subsidy)
          subsidy_params = {
            sym: subsidy[:id],
            name: subsidy[:name],
            desc: subsidy[:desc],
            value: subsidy[:value] || 0,
            abilities: subsidy[:abilities] || [],
          }
          company = Engine::Company.new(**subsidy_params)
          @companies << company
          update_cache(:companies)
          company
        end

        def assign_boomtown_subsidy(hex, corporation)
          subsidy = company_by_id('S8')
          subsidy.all_abilities.each do |ability|
            ability.hexes << hex.id if ability.type == :tile_lay
            ability.corporation = corporation.id if ability.type == :close
          end
        end

        def action_processed(action)
          super
          return unless @round.merger?

          remove_cheater_slots!
          clear_graph
        end

        def remove_cheater_slots!
          @hexes.each do |hex|
            hex.tile.cities.each do |city|
              tokens = city.tokens
              next if tokens.size <= city.normal_slots

              overflow = tokens.drop(city.normal_slots).compact
              tokens.replace(tokens.take(city.normal_slots))
              while (open_slot = tokens.index(nil)) && !overflow.empty?
                tokens[open_slot] = overflow.shift
              end
              tokens.concat(overflow)
            end
          end
        end

        def apply_subsidy(corporation)
          return unless (subsidy = corporation.companies.first)

          case subsidy.id
          when 'S10'
            subsidy.owner.tokens.first.hex.tile.icons << Engine::Part::Icon.new('18_usa/plus_ten', 'plus_ten', true)
            subsidy.close!
          when 'S11'
            subsidy.owner.tokens.first.hex.tile.icons << Engine::Part::Icon.new('18_usa/plus_ten_twenty', 'plus_ten_twenty', true)
            subsidy.close!
          when *self.class::CASH_SUBSIDIES
            @log << "Subsidy contributes #{format_currency(subsidy.value)}"
            @bank.spend(subsidy.value, corporation.owner)
          when 'S16'
            if subsidy.abilities.first.hexes.empty?
              @log << "#{subsidy.name} has NO RESOURCES and closes"
              subsidy.close!
            end
          end
        end
      end
    end
  end
end
