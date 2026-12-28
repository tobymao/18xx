# frozen_string_literal: true

# backtick_javascript: true

require_relative 'game_error'
require_relative 'route'

module Engine
  class AutoRouter
    TIMEOUT_CHECK_INTERVAL = 256
    FRAME_SLICE_SECONDS = 0.03
    RESCUED = (defined?(JS::Error) ? [StandardError, JS::Error] : [StandardError]).freeze

    attr_accessor :running

    def initialize(game, flash = nil)
      @game = game
      @train_autoroute_group = @game.class::TRAIN_AUTOROUTE_GROUPS
      @next_hexside_bit = 0
      @flash = flash
    end

    def compute(corporation, **opts)
      @running = true
      @route_timeout = opts[:route_timeout] || 10
      trains = @game.route_trains(corporation).sort_by(&:price)
      start_path_search(trains, corporation, **opts)
      after_next_paint { walk_path_between_frames(opts[:callback]) }
    rescue *RESCUED => e
      path_walk_failed(e, opts[:routes] || [], opts[:callback])
    end

    def route(trains_to_routes, callback)
      %x{
        (new Autorouter(#{self}, #{trains_to_routes}, #{callback})).autoroute();
      }
    end

    def real_revenue(routes)
      routes.each { |route| route.routes = routes }
      routes.each { |route| route.clear_cache!(only_routes: true) }
      @game.routes_revenue(routes)
    rescue GameError
      -1
    end

    def path(trains, corporation, **)
      start_path_search(trains, corporation, **)
      walk_path_slice { path_search_finished? }
      finish_path_search
    end

    def too_many_stops?(city_stops, town_stops, train, connection_cost = 0)
      limit = route_stop_limit(train)
      return false unless limit

      (limit[:city] ? city_stops + connection_cost > limit[:city] : false) ||
        (limit[:town] ? town_stops > limit[:town] : false)
    end

    def stop_limited?(trains)
      index = 0
      while index < trains.size
        limit = route_stop_limit(trains[index])
        return true if limit[:city] || limit[:town]

        index += 1
      end
      false
    end

    def route_stop_limit(train)
      @max_route_stops ||= {}
      return @max_route_stops[train] if @max_route_stops.key?(train)

      @max_route_stops[train] = @game.max_route_stops(train)
    end

    def shared_track?(path)
      return @shared_track[path] if @shared_track&.key?(path)

      value = @game.shared_track?(path)
      @shared_track[path] = value if @shared_track
      value
    end

    # inputs:
    #   connection is a route's connection_data
    #   hexside_bits is a map of hexside_id to bit number
    # returns:
    #   the bitfield (array of ints) representing all hexsides in the connection path
    # updates:
    #   new hexsides are added to hexside_bits
    def bitfield_from_connection(connection, hexside_bits)
      bitfield = [0]
      connection.each do |conn|
        all_paths = conn[:chain][:paths]
        paths = all_paths.reject { |path| shared_track?(path) }
        next if paths.empty?

        if paths.size == 1 && all_paths.size > 1
          paths[0].edges.each { |edge| check_edge_and_set(bitfield, edge.id, hexside_bits) }
        elsif paths.size == 1 # special case for tiny intra-tile path like in 18NewEngland (issue #6890)
          hexside_left = paths[0].nodes[0].id
          check_edge_and_set(bitfield, hexside_left, hexside_bits)
          if paths[0].nodes.size > 1 # local trains may not have a second node
            hexside_right = paths[0].nodes[1].id
            check_edge_and_set(bitfield, hexside_right, hexside_bits)
          end
        else
          (paths.size - 1).times do |index|
            # hand-optimized ruby gives faster opal code
            node1 = paths[index]
            node2 = paths[index + 1]
            case node1.edges.size
            when 1
              # node1 has 1 edge, connect it to first edge of node2
              hexside_left = node1.edges[0].id
              hexside_right = node2.edges[0].id
              check_and_set(bitfield, hexside_left, hexside_right, hexside_bits)
            when 2
              # node1 has 2 edges, connect them as well as 2nd edge to first node2 edge
              hexside_left = node1.edges[0].id
              hexside_right = node1.edges[1].id
              check_and_set(bitfield, hexside_left, hexside_right, hexside_bits)
              hexside_left = hexside_right
              hexside_right  = node2.edges[0].id
              check_and_set(bitfield, hexside_left, hexside_right, hexside_bits)
            else
              LOGGER.debug do
                "  ERROR: auto-router found unexpected number of path node edges #{node1.edges.size}. "\
                  'Route combos may be be incorrect'
              end
            end
          end
        end
      end
      bitfield
    end

    def check_and_set(bitfield, hexside_left, hexside_right, hexside_bits)
      check_edge_and_set(bitfield, hexside_left, hexside_bits)
      check_edge_and_set(bitfield, hexside_right, hexside_bits)
    end

    def check_edge_and_set(bitfield, hexside_edge, hexside_bits)
      if hexside_bits.include?(hexside_edge)
        set_bit(bitfield, hexside_bits[hexside_edge])
      else
        hexside_bits[hexside_edge] = @next_hexside_bit
        set_bit(bitfield, @next_hexside_bit)
        @next_hexside_bit += 1
      end
    end

    # bitfield is an array of integers, can be expanded by this call if necessary
    # bit is a bit number, 0 is lowest bit, 32 will jump to the next int in the array, and so on
    def set_bit(bitfield, bit)
      entry = (bit / 32).to_i
      mask = 1 << (bit & 31)
      add_count = entry + 1 - bitfield.size
      while add_count.positive?
        bitfield << 0
        add_count -= 1
      end
      bitfield[entry] |= mask
    end

    private

    def start_path_search(trains, corporation, **opts)
      @static = opts[:routes] || []
      @path_timeout = opts[:path_timeout] || 30
      @route_limit = opts[:route_limit] || 10_000

      @connections = {}

      @shared_track = {}
      @max_route_stops = {}
      @tokened_nodes = {}
      @corporation = corporation
      @graph = @game.graph_for_entity(corporation)
      @nodes = @graph.connected_nodes(corporation).keys.sort_by do |node|
        revenue = trains
          .map { |train| node.route_revenue(@game.phase, train) }
          .max
        [
          node.tokened_by?(corporation) ? 0 : 1,
          node.offboard? ? 0 : 1,
          -revenue,
        ]
      end
      @node_index = 0
      @needs_token = @game.method(:check_route_token).owner == Game::Base

      @path_walk_timed_out = false
      @walk_count = 0
      @path_walk_seconds = 0

      @skip_paths = if @train_autoroute_group.nil?
                      @static.flat_map(&:paths).reject { |path| shared_track?(path) }.to_h { |path| [path, true] }
                    elsif @train_autoroute_group == :each_train_separate
                      # all trains have their own autoroute group so it's not possible to fill skip_paths
                      {}
                    else # rubocop:disable Lint/DuplicateBranch
                      # NOTE: there is room for an optimization here. In the case of TRAIN_AUTOROUTE_GROUP being an array,
                      # we need to compare the train types that are prefilled and the train types that will be searched and
                      # if there is overlap and all the trains that are being searched can't visit the path it can be in skip_path
                      {}
                    end

      # if only routing for subset of trains, omit the trains we won't assemble routes for
      skip_trains = @static.flat_map(&:train).to_a
      @trains = trains - skip_trains

      @train_routes = Hash.new { |h, k| h[k] = [] }    # map of train to route list
      @hexside_bits = Hash.new { |h, k| h[k] = 0 }     # map of hexside_id to bit number
      @next_hexside_bit = 0
    end

    def path_search_finished?
      @path_walk_timed_out || @node_index >= @nodes.size
    end

    def path_timed_out?
      path_walk_seconds > @path_timeout
    end

    def path_walk_seconds
      @path_walk_seconds + (Time.now - @slice_start)
    end

    def walk_path_slice
      @slice_start = Time.now
      walk_next_node until yield
    ensure
      @path_walk_seconds = path_walk_seconds
    end

    def walk_next_node
      if path_timed_out?
        LOGGER.debug('Path timeout reached')
        @path_walk_timed_out = true
        return
      end

      node = @nodes[@node_index]
      LOGGER.debug { "Path search: #{@node_index} / #{@nodes.size} - paths starting from #{node.hex.name}" }
      @node_index += 1

      graph = @graph
      corporation = @corporation
      trains = @trains
      skip_paths = @skip_paths
      connections = @connections
      train_routes = @train_routes
      hexside_bits = @hexside_bits
      walk_count = @walk_count
      needs_token = @needs_token

      walk_corporation = graph.no_blocking? ? nil : corporation
      graph.walk_token(node, corporation: walk_corporation, skip_paths: skip_paths, links: true,
                             revisit: true) do |_, vp|
        next :abort if @path_walk_timed_out

        walk_count += 1
        if (walk_count % TIMEOUT_CHECK_INTERVAL).zero? && path_timed_out?
          LOGGER.debug('Path timeout reached during a node walk')
          @path_walk_timed_out = true
          next :abort
        end

        paths = vp.keys
        next if ends_on_bare_track?(paths)

        id = connection_id(paths)
        next if !id || connections[id]

        chains = []
        chain = []
        left = nil
        right = nil
        last_left = nil
        last_right = nil

        paths.each do |path|
          if path.path?
            chain << path
            a, b = path.nodes
            if a || b
              if a && b
                if a == last_left || b == last_right
                  left = b
                  right = a
                else
                  left = a
                  right = b
                end
                chains << { nodes: [left, right], paths: chain }
                last_left = left
                last_right = right
                left = nil
                right = nil
                chain = []
              elsif !left
                left = a || b
              elsif !right
                right = a || b
                chains << { nodes: [left, right], paths: chain }
                last_left = left
                last_right = right
                left = nil
                right = nil
                chain = []
              end
            end
          else
            chain = []
            left = nil
            right = nil
            chains << path.chain
            last_left, last_right = path.nodes
          end
        end

        # a 1-city Local train will have no chains but will have a left; route.revenue will reject if not valid for game
        if chains.empty?
          next unless left

          chains << { nodes: [left, nil], paths: [] }
        elsif reuses_city?(chains)
          next :abort
        end

        connection = chains.map do |c|
          { left: c[:nodes][0], right: c[:nodes][1], chain: c }
        end
        connections[id] = connection

        next if needs_token && !tokened_connection?(connection)

        bitfield = bitfield_from_connection(connection, hexside_bits)
        # count unique city and town stops
        city_stops = 0
        town_stops = 0
        seen_stop_nodes = {}
        connection_index = 0
        while connection_index < connection.size
          conn = connection[connection_index]
          left = conn[:left]
          right = conn[:right]
          if left && !seen_stop_nodes[left]
            seen_stop_nodes[left] = true
            stop_index = 0
            stops = left.stops
            while stop_index < stops.size
              if stops[stop_index].town?
                town_stops += 1
              else
                city_stops += 1
              end
              stop_index += 1
            end
          end
          if right && !seen_stop_nodes[right]
            seen_stop_nodes[right] = true
            stop_index = 0
            stops = right.stops
            while stop_index < stops.size
              if stops[stop_index].town?
                town_stops += 1
              else
                city_stops += 1
              end
              stop_index += 1
            end
          end
          connection_index += 1
        end
        connection_cost = stop_limited?(trains) ? @game.auto_router_connection_cost(connection, corporation) : nil

        # each train has opportunity to vote to abort a branch of this node's path-walk tree
        path_abort = trains.dup

        # build a test route for each train, use route.revenue to check for errors, keep the good ones
        trains.each do |train|
          if too_many_stops?(city_stops, town_stops, train, connection_cost || 0)
            path_abort.delete(train)
            next
          end

          route = Engine::Route.new(
            @game,
            @game.phase,
            train,
            # we have to clone to prevent multiple routes having the same connection array.
            # If we don't clone, then later route.touch_node calls will affect all routes with
            # the same connection array
            connection_data: connection.clone,
            bitfield: bitfield,
            router_cost: connection_cost,
          )
          route.routes = [route]
          # defer route combination checks until we have the full combination of routes to check
          route.revenue(suppress_check_route_combination: true)
          train_routes[train] << route
        rescue RouteTooLong
          # ignore for this train, and abort walking this path if ignored for all trains
          path_abort.delete(train)
        rescue ReusesCity
          path_abort.clear
        rescue NoToken, RouteTooShort, GameError # rubocop:disable Lint/SuppressedException
        end

        next :abort if path_abort.empty?
      end

      @walk_count = walk_count
    end

    def reuses_city?(chains)
      return false if chains.size == 1

      seen = {}
      index = 0
      while index < chains.size
        left, right = chains[index][:nodes]
        seen[left] = true
        return true if right && seen[right] && !right.revisitable?

        seen[right] = true
        index += 1
      end
      false
    end

    def tokened_connection?(connection)
      index = 0
      while index < connection.size
        conn = connection[index]
        return true if tokened_node?(conn[:left]) || tokened_node?(conn[:right])

        index += 1
      end
      false
    end

    def tokened_node?(node)
      return false unless node
      return @tokened_nodes[node] if @tokened_nodes.key?(node)

      @tokened_nodes[node] = node.stops.any? { |stop| @game.city_tokened_by?(stop, @corporation) }
    end

    def finish_path_search
      # Check that there are no duplicate hexside bits (algorithm error)
      LOGGER.debug do
        "Evaluated #{@connections.size} paths, found #{@next_hexside_bit} unique hexsides, and found valid routes "\
          "#{@train_routes.map { |k, v| k.name + ':' + v.size.to_s }.join(', ')} in: #{@path_walk_seconds}"
      end

      @static.each do |route|
        # recompute bitfields of passed-in routes since the bits may have changed across auto-router runs
        route.bitfield = bitfield_from_connection(route.connection_data, @hexside_bits)
        @train_routes[route.train] = [route] # force this train's route to be the passed-in one
      end

      @train_routes.each do |train, routes|
        @train_routes[train] = routes.sort_by(&:revenue).reverse.take(@route_limit)
      end

      result = [@train_routes, @path_walk_timed_out]
      clear_path_search
      result
    end

    def clear_path_search
      @static = @connections = @graph = @nodes = @skip_paths = @trains = @train_routes = @hexside_bits = nil
    end

    def ends_on_bare_track?(paths)
      last = paths.last
      last.path? && last.nodes.empty?
    end

    def connection_id(paths)
      first = paths[0]
      # use the Local train's 1 city instead of any paths as their key;
      # only 1 train can visit each city, but we want Locals to be able to
      # visit multiple different cities if a corporation has more than one
      # of them
      return [first.nodes[0]] if paths.size == 1 && first.path? && first.nodes.size == 1

      path_ids = []
      chain_ids = []
      connected_size = 0
      left_stop = false
      index = 0
      while index < paths.size
        path = paths[index]
        if path.path?
          path_ids << path.object_id
          node_count = path.nodes.size
          if node_count > 1 || (node_count == 1 && left_stop)
            connected_size = path_ids.size
            left_stop = false
          elsif node_count == 1
            left_stop = true
          end
        else
          path_ids.pop while path_ids.size > connected_size
          chain = path.chain
          chain[:paths].each { |chain_path| path_ids << chain_path.object_id }
          chain_ids << chain[:id] if chain[:paths].empty?
          connected_size = path_ids.size
          left_stop = false
        end
        index += 1
      end
      return if path_ids.size > connected_size

      path_ids.sort!
      [path_ids, chain_ids]
    end

    def walk_path_between_frames(callback)
      return clear_path_search unless @running

      begin
        walk_path_slice { path_search_finished? || Time.now - @slice_start > FRAME_SLICE_SECONDS }
        return next_frame { walk_path_between_frames(callback) } unless path_search_finished?

        train_routes, path_walk_timed_out = finish_path_search
      rescue *RESCUED => e
        return path_walk_failed(e, @static || [], callback)
      end

      @flash&.call('Auto route path walk failed to complete (PATH TIMEOUT)') if path_walk_timed_out
      route(train_routes, callback)
    end

    def path_walk_failed(error, static_routes, callback)
      LOGGER.error("path walk failed for #{@corporation&.name} in #{@game.class.title} "\
                   "after #{@node_index} of #{@nodes&.size} start nodes: #{error.class}: #{error.message}\n"\
                   "#{Array(error.backtrace).join("\n")}")
      clear_path_search
      @running = false
      @flash&.call("Auto route path walk failed to complete (#{error.message})")
      callback&.call(static_routes)
    end

    def after_next_paint(&block)
      next_frame { next_frame(&block) }
    end

    def next_frame(&block)
      `next_frame(#{block})`
    end

    %x{
      const FRAME_SLICE_MS = #{FRAME_SLICE_SECONDS * 1000};

      class Autorouter {
        constructor(router, trains_to_routes_map, update_callback) {
          this.router = router;
          this.trains_to_routes_map = trains_to_routes_map;
          this.update_callback = update_callback;
        }

        // Give an upper bound estimate for the revenue for the routes. Ideally, this is as tight as possible since it reduces
        // the number of calls to the real revenue function which is quite heavy. This returns -1 if the routes are invalid.
        estimate_revenue(routes_metadata) {
          if (routes_metadata.invalid_because_overlap) {
            return -1;
          }
          return routes_metadata.estimate_revenue;
        }


        // This is a heuristic to determine if we should continue exploring theroutes. If we have a route combo prefix that is
        // invalid and we know can't become true, we should return false here. Ideally we return false as often as possible since
        // this will prune the search space and make the autorouter faster.
        is_worth_adding_trains(routes, routes_metadata, current_train_data) {
          // If we hit an invalid overlap, we know we will always return -1 from estimate_revenue even if we add more trains, so
          // we can stop exploring this route combo prefix.
          if (routes_metadata.invalid_because_overlap) {
              return false;
          }

          // TODO: I wonder if it's always true that revenue is less than
          // or equal to the sum of the revenues of trains individually
          // Bound the remaining trains by the best route for each one that
          // does not overlap the routes already chosen for its train group.
          // This is tighter than always using each train's single best route,
          // and is still an upper bound on any completion of this prefix.
          let max_revenue = routes_metadata.estimate_revenue + current_train_data.max_revenue;
          for (let train_data = current_train_data; train_data; train_data = train_data.next_train_data) {
            const group_bits = routes_metadata.bitfield[train_data.train_group];
            const other_trains_revenue = max_revenue - best_route_revenue(train_data.routes);
            let best = 0;
            // routes are sorted by revenue, so the first one that fits is the best
            for (const route of train_data.routes) {
              if (!route || route.estimate_revenue <= 0) {
                break;
              }
              if (other_trains_revenue + route.estimate_revenue <= this.best_revenue_so_far) {
                break;
              }
              if (!js_route_bitfield_conflicts(route.bitfield, group_bits)) {
                best = route.estimate_revenue;
                break;
              }
            }
            max_revenue = other_trains_revenue + best;
            if (max_revenue <= this.best_revenue_so_far) {
              return false;
            }
          }

          return true;
        }

        // This is the helper function which does all the bookkeeping of metadata about the current route combo. It is likely
        // this will be extended with more fields if we add more hueristics
        add_train_to_routes_metadata(
          route,
          train_group,
          metadata,
        ) {
          let bitfield = [...metadata.bitfield];
          bitfield[train_group] = js_route_bitfield_merge(
              route.bitfield,
              bitfield[train_group],
          );
          return {
            estimate_revenue:
              metadata.estimate_revenue + route.estimate_revenue,
            bitfield,
            invalid_because_overlap:
              metadata.invalid_because_overlap ||
              js_route_bitfield_conflicts(
                route.bitfield,
                metadata.bitfield[train_group],
              ),
          };
        }

        // This is the base case metadata that should match the structure of add_train_to_routes_metadata
        get_empty_metadata(number_train_groups) {
          return {
            estimate_revenue: 0,
            bitfield: new Array(number_train_groups).fill(null).map(() => []),
            invalid_because_overlap: false,
          };
        }

        async autoroute() {
          this.start_of_all = this.start_of_execution_tick = performance.now();
          this.best_revenue_so_far = 0; // the best revenue we have found for a valid set of trains
          this.best_routes = []; // the best set of routes
          let trains_to_routes = Array.from(this.trains_to_routes_map).map(
            ([train, routes]) => [...routes, null], // add a null route to the end for the "no route for this train" case
          );

          if (trains_to_routes.length === 0) {
            this.router.running = false;
            this.update_callback([]);
            return;
          }

          for (let i = 0; i < trains_to_routes.length; ++i) {
            // the last route is the null route so skip it
            for (let j = 0; j < trains_to_routes[i].length - 1; ++j) {
              trains_to_routes[i][j].estimate_revenue = trains_to_routes[i][j].revenue;
            }
          }
          let train_data = null;
          let number_train_groups = 0;
          trains_to_routes.forEach((routes) => {
            let train_group = 0;
            const game_group_rules = this.router.train_autoroute_group;
            if (game_group_rules == "each_train_separate") {
              train_group = number_train_groups;
              ++number_train_groups;
            } else if (Array.isArray(game_group_rules) && routes.length > 0) {
              const train_name = routes[0].$train().$name();
              train_group = game_group_rules.findIndex(group => group.includes(train_name)) + 1;
              number_train_groups = game_group_rules.length + 1;
            } else {
              number_train_groups = 1;
            }
            train_data = {
              routes,
              train_group,
              next_train_data: train_data,
              max_revenue: best_route_revenue(routes) + (train_data?.max_revenue ?? 0),
            };
          });
          this.find_best_combo([], this.get_empty_metadata(number_train_groups), train_data).then(() => {
            let best_routes = this.best_routes;
            // Fix up the revenue calculations since routes revenue can be
            // impacted by each other
            this.router.$real_revenue(best_routes)
            this.router.running = false
            Opal.LOGGER.$info("routing phase took " + (performance.now() - this.start_of_all) + "ms")
            this.update_callback(best_routes);
          }).catch((e) => {
            let best_routes = this.best_routes;
            this.router.flash("Auto route selection failed to complete (" + e + ")");
            Opal.LOGGER.$error("routing phase failed with: " + e);
            Opal.LOGGER.$error("routing exception backtrace:\n" + e.stack);
            this.router.running = false;
            this.router.$real_revenue(best_routes)
            this.update_callback(best_routes);
          });
        }

        // This is the heavy recursive function which searches all combinations of routes per train. The high level view is that
        // the function recursively picks a route per train and checks if the route combo is better than the best route combo.
        // route_combo -- An array of routes that represents the prefix of selected routes per train
        // selected_routes_metadata : a bag of information to make searching faster which represents all the important
        //      information about the current route combo.
        // current_train_data : a bunch of information about the current train we are selecting a route for. This is a recursive
        //      data structure where we have a layer per train (.next_train_data).
        async find_best_combo(
          route_combo,
          starting_combo_metadata,
          current_train_data,
        ) {
          const next_trains_revenue = current_train_data.next_train_data?.max_revenue ?? 0;

          for (let route of current_train_data.routes) {
            const max_revenue = starting_combo_metadata.estimate_revenue + (route?.estimate_revenue ?? 0) + next_trains_revenue;
            if (max_revenue <= this.best_revenue_so_far) {
              continue;
            }

            if (await this.check_if_we_should_break()) {
              return;
            }

            let current_routes_metadata = starting_combo_metadata;
            if (route) { // route is null for the "empty route"
              current_routes_metadata = this.add_train_to_routes_metadata(
                route,
                current_train_data.train_group,
                starting_combo_metadata,
              );
              route_combo.push(route);
            }

            // if we have selected a route for every train, let's evaluate the route combo
            if (current_train_data.next_train_data === null) {
              let estimate = this.estimate_revenue(current_routes_metadata);
              if (estimate > this.best_revenue_so_far) {
                let revenue = this.router.$real_revenue(route_combo);
                if (revenue > this.best_revenue_so_far) {
                  this.best_revenue_so_far = revenue;
                  this.best_routes = route_combo.map((r) => r.$clone());
                  this.render = true;
                }
              }
            // if we have more trains to pick routes for, check if it's worth exploring and if so, explore!
            } else if (this.is_worth_adding_trains(route_combo, current_routes_metadata, current_train_data.next_train_data)) {
              await this.find_best_combo(route_combo, current_routes_metadata, current_train_data.next_train_data);
            }

            if (route) { // "unselect" the route for this train
                console.assert(route_combo.pop() === route, "AutoRouter: popped wrong route");
            }
          }
        }

        // This is a helper function to check if we should break out of the autorouter loop and update the UI.
        async check_if_we_should_break() {
          if (performance.now() - this.start_of_execution_tick > FRAME_SLICE_MS) {
            if (this.render) {
                this.router.$real_revenue(this.best_routes)
                this.update_callback(this.best_routes)
                this.render = false;
            }
            if (performance.now() - this.start_of_all > this.router.route_timeout * 1000) {
                throw new Error('ROUTE_TIMEOUT');
            }
            await new Promise(next_frame);
            if (!this.router.running) {
              return true;
            }
            this.start_of_execution_tick = performance.now();
            return false;
          }
        }
      }

      function best_route_revenue(routes) {
        "use strict";
        return Math.max(routes[0]?.estimate_revenue ?? 0, 0);
      }

      function js_route_bitfield_conflicts(a, b) {
        "use strict";
        let index = Math.min(a.length, b.length) - 1;
        while (index >= 0) {
          if ((a[index] & b[index]) != 0) return true;
          index -= 1;
        }
        return false;
      }

      function js_route_bitfield_merge(a, b) {
        "use strict";
        let max = Math.max(a.length, b.length);
        let result = [];
        for (let i = 0; i < max; ++i) {
          result.push((a[i] ?? 0) | (b[i] ?? 0));
        }
        return result;
      }

      function next_frame(callback) {
        "use strict";
        requestAnimationFrame(callback);
      }
    }
  end
end
