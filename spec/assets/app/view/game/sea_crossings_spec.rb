# frozen_string_literal: true

require './spec/spec_helper'
require_relative '../../../../lib/engine/game/g_18_oe/route_helpers'
require_relative '../../../../lib/engine/game/g_18_oe/helpers'
require 'view/game/sea_crossings'
require 'view/game/part/track'

module View
  module Game
    describe SeaCrossings do
      include_context 'with 18OE route helpers'

      let(:corp) { game.corporation_by_id('DSJ') }
      let(:four) { buy_train!('4') }
      let(:component) { described_class.new(nil, routes: routes, start_pos: [1, 1], game: game) }

      def rendered
        calls = []
        allow(component).to receive(:route_prop) { |index, prop| prop == :color ? %w[#A40122 #099FFA #F9A01B][index] : 8 }
        allow(component).to receive(:h) do |tag, props = {}, children = nil|
          calls << [tag, props, children]
          [tag, props, children]
        end
        component.render
        calls
      end

      def coords(hex_id)
        Hex.coordinates(game.hex_by_id(hex_id), [1, 1])
      end

      def pulled(hex_id, toward_id, distance)
        x, y = coords(hex_id)
        tx, ty = coords(toward_id)
        length = Math.hypot(tx - x, ty - y)
        [x + ((tx - x) * distance / length), y + ((ty - y) * distance / length)]
      end

      def polylines
        rendered.select { |tag, _, _| tag == :polyline }.map { |_, props, _| props[:attrs] }
      end

      def points_of(attrs)
        attrs[:points].split.map { |pair| pair.split(',').map(&:to_f) }
      end

      def offset_from_line(point, hex_a, hex_b)
        ax, ay = coords(hex_a)
        bx, by = coords(hex_b)
        length = Math.hypot(bx - ax, by - ay)
        (((point[0] - ax) * (by - ay)) - ((point[1] - ay) * (bx - ax))) / length
      end

      def gap(point, hex_id)
        Math.hypot(point[0] - coords(hex_id)[0], point[1] - coords(hex_id)[1])
      end

      before do
        baltic!
        token!('I50', corp)
        token!('I52', corp)
      end

      context 'with one crossing' do
        let(:routes) { [route_through(four, city('I50'), city('I52'), town('H55'))] }

        it 'draws one dashed polyline from København via the port markers to Malmö, without a zone label' do
          expect(polylines.size).to eq(1)
          attrs = polylines.first
          expect(attrs).to include(fill: 'none', stroke: '#A40122', 'stroke-width': 8, 'stroke-dasharray': '18 12',
                                   'stroke-linecap': 'round', 'stroke-linejoin': 'round')
          pts = points_of(attrs)
          expect(pts.size).to eq(4)
          start = pulled('I50', 'H49', 29)
          finish = pulled('I52', 'J51', 29)
          expect(pts[0]).to match([be_within(0.01).of(start[0]), be_within(0.01).of(start[1])])
          expect(pts[1]).to match([be_within(0.01).of(coords('H49')[0]), be_within(0.01).of(coords('H49')[1])])
          expect(pts[2]).to match([be_within(0.01).of(coords('J51')[0]), be_within(0.01).of(coords('J51')[1])])
          expect(pts[3]).to match([be_within(0.01).of(finish[0]), be_within(0.01).of(finish[1])])
          expect(rendered.map(&:first)).not_to include(:text, :line)
          expect(rendered.last[1][:attrs]).to include('pointer-events': 'none')
        end
      end

      context 'with routes sharing a sea leg' do
        let(:three) { buy_train!('3') }
        let(:first_route) { route_through(four, city('I50'), city('I52'), town('H55')) }
        let(:second_route) { route_through(three, city('I50'), city('C48')) }
        let(:routes) { [first_route, second_route].each { |r| r.routes = [first_route, second_route] } }

        it 'joins the shared lane to the unshared leg at the marker with a single continuous line (§11.3.8)' do
          expect(polylines.size).to eq(2)
          first, second = polylines.map { |a| points_of(a) }
          expect(polylines.map { |a| a[:stroke] }).to eq(%w[#A40122 #099FFA])
          expect(offset_from_line(second[0], 'I50', 'H49').abs).to be_within(0.01).of(6)
          lane = offset_from_line(second[0], 'I50', 'H49')
          expect(offset_from_line(second[1], 'I50', 'H49')).to be_within(0.01).of(lane / 2)
          expect(offset_from_line(second[1], 'H49', 'E46')).to be_within(0.01).of(lane / 2)
          expect(offset_from_line(second[2], 'H49', 'E46')).to be_within(0.01).of(0)
          expect(offset_from_line(second.last, 'E46', 'C48')).to be_within(0.01).of(0)
          expect(gap(second.last, 'C48')).to be_within(0.01).of(29)
          expect(offset_from_line(first[0], 'I50', 'H49').abs).to be_within(0.01).of(6)
          expect(offset_from_line(first[0], 'I50', 'H49') + offset_from_line(second[0], 'I50', 'H49')).to be_within(0.01).of(0)
        end
      end

      context 'with routes sharing a sea leg at a route node' do
        let(:three) { buy_train!('3') }
        let(:first_route) { route_through(four, city('I50'), city('I52'), town('H55')) }
        let(:second_route) { route_through(three, city('I50'), city('C48')) }
        let(:routes) { [first_route, second_route].each { |r| r.routes = [first_route, second_route] } }

        it 'stops each line at the city edge plus half its stroke width along its own lane' do
          expect(polylines.size).to eq(2)
          polylines.each { |a| expect(gap(points_of(a).first, 'I50')).to be_within(0.01).of(Math.sqrt((29**2) + (6**2))) }
        end
      end

      context 'with a crossing that bends' do
        let(:crossing) { game.sea_crossing(:crossing, ['I50', 5], ['D41', 0], [city('I50'), town('D41')]) }
        let(:routes) { [double(chains: [{ crossing: crossing }])] }

        it 'passes through the centre of an interior waypoint on an unshared leg' do
          waypoint = SeaCrossings::Path.for(game).straighten(SeaCrossings::Path.for(game).path(*crossing.hexes, crossing),
                                                             crossing)[1..-2].first
          expect(waypoint).not_to be_nil
          wx, wy = Hex.coordinates(waypoint, [1, 1])
          expect(points_of(polylines.first)).to include([be_within(0.01).of(wx), be_within(0.01).of(wy)])
        end
      end

      context 'with routes leaving København by the same sea to Stavanger and New York' do
        let(:five) { buy_train!('5') }
        let(:first_route) do
          lay_code!('D41', 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0')
          explicit_route(four, city('I50'), town('D41'))
        end
        let(:second_route) { explicit_route(five, city('I50'), offboard('N1')) }
        let(:routes) { [first_route, second_route].each { |r| r.routes = [first_route, second_route] } }

        def hex_sequence(attrs)
          points_of(attrs).map do |x, y|
            game.hexes.min_by { |hex| Math.hypot(Hex.coordinates(hex, [1, 1])[0] - x, Hex.coordinates(hex, [1, 1])[1] - y) }
          end
        end

        def lane_side(points, index, hexes)
          ax, ay = Hex.coordinates(hexes[index], [1, 1])
          bx, by = Hex.coordinates(hexes[index + 1], [1, 1])
          mx = (points[index][0] + points[index + 1][0]) / 2.0
          my = (points[index][1] + points[index + 1][1]) / 2.0
          ((bx - ax) * (my - ay)) - ((by - ay) * (mx - ax))
        end

        it 'keeps the first route on one side of its travel along every shared leg and splits after the junction' do
          first, second = polylines
          first_hexes = hex_sequence(first)
          second_hexes = hex_sequence(second)
          shared = (1..(first_hexes.size - 3)).select do |i|
            second_hexes.each_cons(2).any? do |a, b|
              [a, b].sort_by(&:id) == [first_hexes[i], first_hexes[i + 1]].sort_by(&:id)
            end
          end
          expect(shared.size).to be >= 2
          sides = shared.map { |i| lane_side(points_of(first), i, first_hexes) }
          expect(sides.map(&:abs)).to all(be > 1)
          expect(sides.map { |side| side <=> 0 }.uniq.size).to eq(1)
          expect(first_hexes.last).not_to eq(second_hexes.last)
        end
      end

      context 'with the Edinburgh–Bergen ferry' do
        let(:routes) { [route_through(four, city('B41'), city('G26'))] }

        it 'draws no dashed line for the ferry' do
          expect(rendered.map(&:first)).to eq([:g])
        end

        it 'colors the printed ferry line with the route color' do
          {
            'C38' => game.hex_by_id('C38').tile.paths,
            'B41' => game.hex_by_id('B41').tile.paths.select { |path| path.exits.include?(1) },
          }.each do |hex_id, ferry_paths|
            tile = game.hex_by_id(hex_id).tile
            track = Part::Track.new(nil, tile: tile, region_use: {}, routes: routes)
            calls = []
            allow(track).to receive(:route_prop) { |_index, prop| prop == :color ? '#A40122' : 8 }
            allow(track).to receive(:h) do |tag, props|
              calls << [tag, props]
              [tag, props]
            end
            track.render
            path_props = calls.select { |tag, props| tag == Part::TrackNodePath && props[:pass] == 1 }.map(&:last)
            colors = path_props.select { |props| ferry_paths.include?(props[:path]) }.map { |props| props[:color] }

            expect(colors).to eq(['#A40122'] * ferry_paths.size)
          end
        end
      end

      context 'with a land-only route' do
        let(:routes) { [route_through(four, city('I52'), town('H55'))] }

        it 'renders nothing but the group' do
          expect(rendered.map(&:first)).to eq([:g])
        end
      end

      describe SeaCrossings::Path do
        include G18OESpecHelpers

        let(:game) { new_game }
        let(:crossing) do
          game.sea_crossing(:crossing, ['I50', 5], ['D41', 0],
                            [game.hex_by_id('I50').tile.cities.first, game.hex_by_id('D41').tile.towns.first])
        end
        let(:crossing_path_finder) { described_class.for(game) }

        def raw_path(from, to)
          crossing_path_finder.path(from, to, crossing)
        end

        def straight(hexes)
          crossing_path_finder.straighten(hexes, crossing)
        end

        def routed(from, to)
          straight(raw_path(from, to))
        end

        def distance(hex)
          crossing_path_finder.send(:land_distance, hex, crossing)
        end

        def sea_line(from, to)
          crossing_path_finder.send(:line_hexes, from, to)
        end

        let(:from_hex) { game.hex_by_id('H49') }

        it 'bends around Jutland on the way to Stavanger, touching only sea hexes between waypoints' do
          to_hex = game.port_marker_hex('D41', 0)
          path = routed(from_hex, to_hex)
          expect(path.first).to eq(from_hex)
          expect(path.last).to eq(to_hex)
          expect(path.size).to be > 2
          path.each_cons(2) do |a, b|
            expect(sea_line(a, b).map { |hex| game.sea_zone(hex.id) }).to all(be)
          end
        end

        it 'keeps mid-route waypoints in open water where the sea is wide' do
          path = routed(from_hex, game.port_marker_hex('N1', 5))
          expect(path[2..-2]).not_to be_empty
          expect(path[2..-2].map { |hex| distance(hex) }).to all(be >= 2)
        end

        it 'has interior waypoints at sea on the Stavanger run, where the water is one hex wide' do
          path = routed(from_hex, game.port_marker_hex('D41', 0))
          expect(path[1..-2]).not_to be_empty
          expect(path[1..-2].map { |hex| distance(hex) }).to all(be >= 1)
        end

        it 'counts the map edge as a coast for sea hexes with only sea neighbours' do
          edge = game.hexes.find do |hex|
            game.sea_zone(hex.id) && hex.all_neighbors.size < 6 && hex.all_neighbors.values.all? { |n| game.sea_zone(n.id) }
          end
          expect(edge).not_to be_nil
          expect(distance(edge)).to eq(1)
        end

        it 'keeps the København to New York line off the map edge' do
          path = routed(from_hex, game.port_marker_hex('N1', 5))
          expect(path[1..-2].map { |hex| hex.all_neighbors.size }).to all(eq(6))
        end

        it 'finds the same raw sea path in either direction' do
          to_hex = game.port_marker_hex('N1', 5)
          expect(raw_path(from_hex, to_hex)).to eq(raw_path(to_hex, from_hex).reverse)
        end

        it 'straightens a hex run the same way in either direction' do
          path = raw_path(from_hex, game.port_marker_hex('N1', 5))
          expect(straight(path).reverse).to eq(straight(path.reverse))
        end

        it 'measures distance to land in hex steps' do
          expect(distance(game.hex_by_id('I50'))).to eq(0)
          expect(distance(from_hex)).to eq(1)
        end

        it 'crosses land once when two seas have no sea-hex link' do
          expect(routed(from_hex, game.hex_by_id('J51'))).to eq([from_hex, game.hex_by_id('J51')])
        end

        it 'returns just the hex for the same hex' do
          expect(routed(from_hex, from_hex)).to eq([from_hex])
        end

        it 'memoises the result' do
          to_hex = game.port_marker_hex('D41', 0)
          expect(raw_path(to_hex, from_hex)).to equal(raw_path(to_hex, from_hex))
        end
      end

      describe 'crossing zone drawing' do
        include G18OESpecHelpers

        def zone_sequence(game, hexes)
          hexes.filter_map { |hex| game.sea_zone(hex.id) }.chunk_while { |a, b| a == b }.map(&:first)
        end

        def crossing_for(game, from, to)
          nodes = [from, to].map { |hex_id, _| game.hex_by_id(hex_id)&.tile&.nodes&.first }
          return if nodes.any?(&:nil?)

          game.sea_crossing(:crossing, from, to, nodes)
        end

        def corner_nick_limit
          80
        end

        def sample_step
          10
        end

        def grid_for(game)
          parity = (game.hexes.first.x - game.hexes.first.y) % 2
          [parity, game.hexes.to_h { |hex| [[hex.x, hex.y], hex] }]
        end

        def grid_q(hex, parity)
          (hex.x - hex.y - parity) / 2.0
        end

        def hex_at(by_grid, parity, q, r)
          s = -q - r
          rq = q.round
          rr = r.round
          rs = s.round
          dq = (rq - q).abs
          dr = (rr - r).abs
          ds = (rs - s).abs
          if dq > dr && dq > ds
            rq = -rr - rs
          elsif dr > ds
            rr = -rq - rs
          end
          by_grid[[(2 * rq) + rr + parity, rr]]
        end

        def straight_zone_sequence(game, path, grid)
          parity, by_grid = grid
          x_step, y_step = Hex::LAYOUT[:pointy]
          runs = []
          path.each_cons(2) do |from, to|
            q1 = grid_q(from, parity)
            r1 = from.y
            q2 = grid_q(to, parity)
            r2 = to.y
            dq = q2 - q1
            dr = r2 - r1
            length = Math.hypot(x_step * ((2 * dq) + dr), y_step * dr)
            steps = [(length / sample_step).ceil, 1].max
            step_length = length / steps
            steps.times do |index|
              t = (index + 0.5) / steps
              hex = hex_at(by_grid, parity, q1 + (dq * t), r1 + (dr * t))
              zone = hex && game.sea_zone(hex.id)
              next unless zone

              if runs.last && runs.last[0] == zone
                runs.last[1] += step_length
              else
                runs << [zone, step_length]
              end
            end
          end
          zones = []
          runs.each do |zone, run_length|
            next if run_length <= corner_nick_limit
            next if zones.last == zone

            zones << zone
          end
          zones
        end

        it 'draws London to New York through the counted zones, not the North Sea' do
          game = new_game(%w[a b])
          crossing = crossing_for(game, ['M28', :offshore], ['N1', 5])
          path_finder = SeaCrossings::Path.for(game)
          raw = path_finder.path(*crossing.hexes, crossing)
          straight = path_finder.straighten(raw, crossing)
          expected = ['English Channel', 'Celtic Sea', 'North Atlantic Ocean']

          expect(zone_sequence(game, raw)).to eq(expected)
          expect(straight_zone_sequence(game, straight, grid_for(game))).to eq(expected)
        end

        it 'draws every port crossing through its counted sea zones on the full map and every scenario' do
          classes = Engine::Game.constants.filter_map do |name|
            mod = Engine::Game.const_get(name)
            next unless mod.is_a?(Module)
            next unless mod.const_defined?(:Game, false)

            klass = mod.const_get(:Game)
            klass if klass <= Engine::Game::G18OE::Game
          end.sort_by(&:name)
          mismatches = []
          classes.each do |klass|
            game = new_game(%w[a b], klass: klass)
            finder = SeaCrossings::Path.for(game)
            grid = grid_for(game)
            anchors = game.ports.flat_map do |hex_id, exits|
              exits.select { |_, data| data[:port] }.map { |exit, _| [hex_id, exit] }
            end
            anchors.each_with_index do |from, i|
              anchors.each_with_index do |to, j|
                next if j <= i || to[0] == from[0]

                crossing = crossing_for(game, from, to)
                next unless crossing&.units
                next unless crossing.hexes.all?

                path = finder.path(*crossing.hexes, crossing)
                zones = zone_sequence(game, path)
                extra = game.port_sea_zones(from) + game.port_sea_zones(to) - 2
                if zones.size != crossing.units - extra
                  mismatches << "#{klass}: #{from.inspect}->#{to.inspect} counted #{crossing.units - extra} drew " \
                                "#{zones.size} (#{zones.join(' > ')})"
                end
                land = path.map(&:id).reject { |id| game.sea_zone(id) || game.hex_by_id(id).tile.color == :blue }
                mismatches << "#{klass}: #{from.inspect}->#{to.inspect} crossed land #{land.inspect}" if land.any?
                straight = finder.straighten(path, crossing)
                straight_zones = straight_zone_sequence(game, straight, grid)
                next if straight_zones == zones

                mismatches << "#{klass}: #{from.inspect}->#{to.inspect} straightened through " \
                              "#{straight_zones.join(' > ')} instead of #{zones.join(' > ')}"
              end
            end
          end

          expect(mismatches).to eq([])
        end
      end
    end
  end
end
