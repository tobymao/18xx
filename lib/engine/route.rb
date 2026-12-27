# frozen_string_literal: true

require_relative 'game_error'

module Engine
  class Route
    attr_accessor :halts, :routes, :bitfield
    attr_reader :last_node, :phase, :train, :abilities, :router_cost

    def initialize(game, phase, train, **opts)
      @game = game
      @phase = phase
      @train = train

      @routes = opts[:routes] || []
      @connection_hexes = opts[:connection_hexes]
      @hexes = opts[:hexes]
      @revenue = opts[:revenue]
      @revenue_str = opts[:revenue_str]
      @subsidy = opts[:subsidy]
      @halts = opts[:halts]
      @abilities = opts[:abilities]
      @node_signatures = opts[:nodes] # node.signature for every node in the route
      @local_length = @game.local_length

      @node_chains = {}
      @connection_data = opts[:connection_data]
      @last_node = nil
      @last_offboard = []
      @stops = nil

      @bitfield = opts[:bitfield] # array of ints used only by auto-routing algorithm
      @router_cost = opts[:router_cost] # extra connection cost used only by auto-routing algorithm
    end

    # Scratch cache shared by callers that derive values from this route.
    def shared_cache
      @shared_cache ||= {}
    end

    def clear_cache!(all: false, only_routes: false)
      @shared_cache&.clear
      @connection_hexes = nil if all
      @node_signatures = nil if all
      @revenue = nil
      @revenue_str = nil
      @check_distance = nil

      return if !all && only_routes

      @ordered_paths = nil
      @ordered_hexes = nil
      @distance_str = nil
      @distance = nil
      @hexes = nil
      @paths = nil
      @stops = nil
      @subsidy = nil
      @visited_stops = nil
      @check_connected = nil
    end

    def reset!
      clear_cache!(all: true)

      @halts = nil
      @connection_data = nil
      @last_node = nil
      @last_offboard = []
    end

    def train=(new_train)
      @train = new_train
      clear_cache!
    end

    def cycle_halts
      return unless @halts

      @halts += 1
      @halts = 0 if @halts > @game.max_halts(self)
      clear_cache!
    end

    def head
      connection_data[0]
    end

    def tail
      connection_data[-1]
    end

    def chains
      connection_data&.map { |c| c[:chain] }
    end

    def node_signatures
      @node_signatures ||= chains.flat_map { |c| c[:nodes] }.uniq.compact.map(&:signature)
    end

    def next_chain(node, chain, other)
      chains = select(node, other, chain)
      index = chains.find_index(chain) || chains.size
      chains[index + 1]
    end

    def select(node, other, keep = nil)
      return [] if node == other

      other_paths = compute_other_paths

      connection_data.each do |c|
        next if c[:chain] == keep

        other_paths.concat(c[:chain][:paths])
      end

      get_node_chains(node, other).reject { |c| c[:paths].intersect?(other_paths) }
    end

    # walk paths from start_node, and only keep connections that end at end_node
    def get_node_chains(start_node, end_node)
      skip_track = @game.skip_route_track_type(@train)
      @node_chains[[start_node, end_node]] ||=
        begin
          new_chains = []
          start_node.paths.each do |start_path|
            start_path.walk(skip_track: skip_track) do |current, visited|
              next unless current.nodes.include?(end_node)

              paths = visited.keys
              new_chains << {
                nodes: [start_node, end_node],
                paths: paths,
                hexes: paths.map(&:hex),
                id: chain_id(paths),
              }
            end
          end
          new_chains.sort_by { |chain| chain[:paths].size } + @game.route_links(start_node, end_node, corporation)
        end
    end

    def segment(chain, left: nil, right: nil)
      nodes = chain[:nodes]

      if left
        right = (nodes - [left])[0]
      else
        left = (nodes - [right])[0]
      end

      { left: left, right: right, chain: chain }
    end

    def touch_node(node)
      if !connection_data.empty? && !local_connection?
        revisited = node.revisitable? && extend!(node)
        unless revisited
          case node
          when head[:left]
            if (chain = next_chain(head[:right], head[:chain], node))
              connection_data[0] = segment(chain, right: head[:right])
            else
              connection_data.shift
              if tail && (chain = select(tail[:right], node)[0])
                # This node can be reached from either the head or the tail of the
                # chain. All head connections have been offered, switch to the tail.
                connection_data << segment(chain, left: tail[:right])
              end
            end
          when tail[:right]
            if (chain = next_chain(tail[:left], tail[:chain], node))
              connection_data[-1] = segment(chain, left: tail[:left])
            else
              connection_data.pop
            end
          when head[:right]
            connection_data.shift
          when tail[:left]
            connection_data.pop
          else
            extend!(node)
          end
        end
        connection_data.pop if @train.local? && connection_data.size == @local_length
      elsif @last_node == node
        @last_node = nil
        connection_data.clear
      elsif @last_node
        connection_data.clear
        if (chain = select(@last_node, node)[0])
          a, b = chain[:nodes]
          a, b = b, a if @last_node == a
          connection_data << { left: a, right: b, chain: chain }
        end
      else
        @last_node = node
        add_single_node_connection(node) if @train.local? && @connection_data.empty?
      end

      @halts = nil
      @routes.each { |r| r.clear_cache!(all: true) }
    end

    # hex with multiple offboards was clicked - determine which one to
    # connect to the route
    #
    # we pick the one next to the first/last node in connected_data
    # If both nodes could connect, cycle through them
    def disambiguate_node(nodes)
      onodes = nodes.select(&:offboard?)

      # find first and last nodes in current route
      list = connection_data.empty? ? [@last_node].compact : [head[:left], tail[:right]]
      return if list.empty?

      # if those match either of the nodes in the tile, use it and remember it
      if (match = onodes.find { |n| list.include?(n) })
        touch_node(match)
        @last_offboard = [match]
        return
      end

      # otherwise use a node on the tile that connects to the current route
      # if multiple, ignore the most recently used one
      candidates = onodes.select { |node| list.any? { |last| select(last, node)[0] } }
      if candidates.size > 1
        touch_node((candidates - @last_offboard)[0])
        @last_offboard = []
      elsif candidates.one?
        touch_node(candidates[0])
        @last_offboard = []
      end
    end

    def touch_nodes(nodes)
      return if nodes.empty?

      if connection_data.empty?
        touch_start_nodes(nodes)
        return
      end

      endpoint = head[:left]
      side = :head
      unless nodes.include?(endpoint)
        endpoint = tail[:right]
        side = :tail
        unless nodes.include?(endpoint)
          fitting = nodes.find { |node| select(head[:left], node)[0] || select(tail[:right], node)[0] }
          touch_node(fitting) if fitting
          return
        end
      end

      adjacent = side == :head ? head[:right] : tail[:left]
      chain = side == :head ? head[:chain] : tail[:chain]
      fitting = nodes.select { |node| node == endpoint || select(adjacent, node, chain)[0] }
      if fitting.size > 1
        replacement = fitting[(fitting.index(endpoint) + 1) % fitting.size]
        replace_route_end(side, adjacent, replacement, chain)
      else
        touch_node(endpoint)
      end
    end

    def paths
      @paths ||= chains.flat_map { |ch| ch[:paths] }
    end

    def paths_for(other_paths)
      paths & other_paths
    end

    def visited_stops
      @visited_stops ||= @game.visited_stops(self)
    end

    def stops
      @stops ||= @game.compute_stops(self)
    end

    def hexes
      # find unique node hexes
      @hexes ||= connection_data
        .flat_map { |c| [c[:left], c[:right]] }
        .chunk(&:itself)
        .to_a # opal has a bug that needs this conversion from enum
        .map { |node, _| node.hex }
        .compact
    end

    def all_hexes
      # All hexes, including those not considered stops (1817 mines)
      # collect unique hexes in path order
      hexes = []
      seen = {}
      route_paths = paths
      index = 0
      while index < route_paths.size
        hex = route_paths[index].hex
        unless seen[hex]
          seen[hex] = true
          hexes << hex
        end
        index += 1
      end
      hexes
    end

    def check_cycles!
      return if @train.local? &&
                connection_data.one? &&
                connection_data[0][:left] == connection_data[0][:right]

      cycles = {}

      connection_data.each do |c|
        right = c[:right]
        cycles[c[:left]] = true
        raise ReusesCity, "Cannot use #{right.hex.name} twice" if cycles[right] && !right.revisitable?

        cycles[right] = true
      end
    end

    def check_overlap!
      @game.check_overlap(@routes)
    end

    def check_connected!
      @check_connected ||= @game.check_connected(self, corporation) || true
    end

    def ordered_paths
      @ordered_paths ||= connection_data.flat_map do |c|
        cpaths = c[:chain][:paths]
        next if cpaths.empty?

        cpaths[0].nodes.include?(c[:left]) ? cpaths : cpaths.reverse
      end.compact
    end

    def ordered_hexes
      @ordered_hexes ||= ordered_paths.map(&:hex).chunk(&:itself).to_a.map(&:first)
    end

    def check_terminals!
      route_paths = paths
      return if route_paths.size < 3

      ordered = ordered_paths
      # terminals cannot be in the middle of the route
      index = 1
      last = ordered.size - 1
      while index < last
        raise GameError, 'Route cannot pass through terminal' if ordered[index].terminal?

        index += 1
      end
    end

    def distance_str
      @distance_str ||= @game.route_distance_str(self)
    end

    def distance
      @distance ||= @game.route_distance(self)
    end

    def check_distance!(visits)
      @check_distance ||= @game.check_distance(self, visits) || true
    end

    def check_other!
      @game.check_other(self)
    end

    def check_route_combination!
      @game.check_route_combination(@routes)
    end

    def revenue(supress_route_token_check: false, suppress_check_route_combination: false)
      @revenue ||=
        begin
          visited = visited_stops
          raise RouteTooShort, 'Route must have at least 2 stops' if !connection_data.empty? && visited.size < 2 && !@train.local?

          token = nil
          visited_index = 0
          # find the first tokened stop
          while visited_index < visited.size
            stop = visited[visited_index]
            if @game.city_tokened_by?(stop, corporation)
              token = stop
              break
            end
            visited_index += 1
          end
          @game.check_route_token(self, token) unless supress_route_token_check

          visited.flat_map(&:groups).flatten.group_by(&:itself).each do |key, group|
            raise GameError, "Cannot use group #{key} more than once" unless group.one?
          end

          check_terminals!
          check_other!
          check_route_combination! unless suppress_check_route_combination
          check_cycles!
          check_distance!(visited)
          check_overlap!
          check_connected!

          @game.revenue_for(self, stops)
        end
    end

    def subsidy
      return nil unless @game.respond_to?(:subsidy_for)

      @subsidy ||= @game.subsidy_for(self, stops)
    end

    def revenue_str
      @revenue_str ||= @game.revenue_str(self)
    end

    def corporation
      @game.train_owner(train)
    end

    def connection_hexes
      @connection_hexes ||= if @train.local? && connection_data.one? && connection_data[0][:chain][:paths].empty?
                              [['local', connection_data[0][:left].hex.id]]
                            else
                              connection_data&.map do |c|
                                {
                                  'from' => c[:left].signature,
                                  'hexes' => c[:chain][:id] || chain_id(c[:chain][:paths]),
                                  'to' => c[:right].signature,
                                }
                              end
                            end
    end

    def connection_hex_ids
      connection_hexes.flat_map { |c| hex_ids_of(c) }
    end

    def connection_data
      return @connection_data if @connection_data

      @connection_data = []
      return @connection_data unless @connection_hexes

      if @connection_hexes.one? && @connection_hexes[0].include?('local')
        if @train.local?
          city_node = @game.hex_by_id(@connection_hexes[0][1]).tile.nodes.find do |n|
            @game.city_tokened_by?(n, corporation)
          end
          return add_single_node_connection(city_node) if city_node
        end
        @connection_hexes.clear
      end

      used = compute_other_paths
      @connection_hexes.each_with_index do |saved, index|
        segment = read_connection(saved, index, used, @connection_data.last)
        unless segment
          @node_signatures = nil
          return @connection_data.clear
        end

        @connection_data << segment
        used.concat(segment[:chain][:paths])
      end

      @node_signatures = nil
      @connection_data
    end

    private

    def touch_start_nodes(nodes)
      if @last_node
        if nodes.include?(@last_node)
          if nodes.one?
            touch_node(@last_node)
          else
            current = nodes.index(@last_node)
            touch_node(@last_node)
            touch_node(nodes[(current + 1) % nodes.size])
          end
        else
          fitting = nodes.find { |node| select(@last_node, node)[0] }
          touch_node(fitting) if fitting
        end
      else
        touch_node(nodes.first)
      end
    end

    def replace_route_end(side, adjacent, replacement, old_chain)
      chain = select(adjacent, replacement, old_chain)[0]
      return unless chain

      if side == :head
        connection_data[0] = segment(chain, right: adjacent)
      else
        connection_data[-1] = segment(chain, left: adjacent)
      end
      @halts = nil
      @routes.each { |r| r.clear_cache!(all: true) }
    end

    def chain_id(paths)
      # deal with ambiguous intra-tile path
      if paths.one? && paths[0].tile.ambiguous_connection?
        node0, node1 = paths[0].nodes.map(&:index).sort
        ["#{paths[0].hex.id} #{node0}.#{node1}"]
      else
        junction_map = {}
        hex_ids = []

        # skip over paths that have a junction we've already seen
        paths.each do |path|
          hex_ids << path.hex.id if !junction_map[path.a] && !junction_map[path.b]
          junction_map[path.a] = true if path.a.junction?
          junction_map[path.b] = true if path.b.junction?
        end

        hex_ids
      end
    end

    def extend!(node)
      head_track, head_pathless = select(head[:left], node).partition { |c| !c[:paths].empty? }
      tail_track, tail_pathless = select(tail[:right], node).partition { |c| !c[:paths].empty? }
      head_chain, tail_chain = [[head_track.first, tail_track.first], [head_pathless.first, tail_pathless.first]].find(&:any?)

      if head_chain
        connection_data.unshift(segment(head_chain, right: head[:left]))
      elsif tail_chain
        connection_data << segment(tail_chain, left: tail[:right])
      end
    end

    def add_single_node_connection(node)
      @connection_data << { left: node, right: node, chain: { nodes: nil, paths: [], hexes: nil, id: nil } }
    end

    def read_connection(saved, index, used, previous)
      hex_ids = hex_ids_of(saved)
      if saved.is_a?(Hash)
        from = node_by_signature(saved['from'])
        to = node_by_signature(saved['to'])
        if from && to
          found = (get_node_chains(from, to) + get_node_chains(to, from)).find do |ch|
            ch[:id] == saved['hexes'] && !ch[:paths].intersect?(used)
          end
          return segment(found, left: from) if found
        end
      end

      candidates = find_matching_chains(hex_ids).reject { |chain| chain[:paths].intersect?(used) }
      if previous
        picked = prefer_saved_nodes(candidates.select { |ch| ch[:nodes].include?(previous[:right]) }) { |ch| ch[:nodes] }
        picked && segment(picked, left: previous[:right])
      elsif @connection_hexes.one?
        picked = candidates.find { |ch| ch[:nodes].any? { |node| @game.city_tokened_by?(node, corporation) } }
        return unless picked

        left, right = picked[:nodes]
        return if !left || !right

        { left: left, right: right, chain: picked }
      else
        read_first_connection(candidates, hex_ids_of(@connection_hexes[index + 1]), used)
      end
    end

    def read_first_connection(candidates, next_hex_ids, used)
      next_candidates = find_matching_chains(next_hex_ids).reject { |chain| chain[:paths].intersect?(used) }
      triples = candidates.flat_map do |a|
        next_candidates.map do |b|
          shared = a[:nodes] & b[:nodes]
          next if !shared.one? || a[:paths].intersect?(b[:paths])

          [a, (a[:nodes] - shared)[0], shared[0], (b[:nodes] - shared)[0]]
        end.compact
      end
      triple = prefer_saved_nodes(triples) { |t| t[1..] }
      triple && { left: triple[1], right: triple[2], chain: triple[0] }
    end

    def hex_ids_of(saved)
      saved.is_a?(Hash) ? saved['hexes'] : saved
    end

    def node_by_signature(signature)
      return unless signature

      hex_id = signature.sub(/-\d+\z/, '')
      index = signature[/\d+\z/].to_i
      @game.hex_by_id(hex_id)&.tile&.nodes&.find { |node| node.index == index }
    end

    def prefer_saved_nodes(options)
      return options.first unless @node_signatures

      options.max_by { |option| yield(option).count { |node| @node_signatures.include?(node.signature) } }
    end

    def find_matching_chains(saved)
      hex_ids = hex_ids_of(saved)
      return [] if !hex_ids || hex_ids.empty?

      start_hex = @game.hex_by_id(hex_ids.first.split.first)
      end_hex = @game.hex_by_id(hex_ids.last.split.first)
      return [] if start_hex.nil? || end_hex.nil?

      matching = []
      start_hex.tile.nodes.each do |start_node|
        end_hex.tile.nodes.each do |end_node|
          next if start_node == end_node

          get_node_chains(start_node, end_node).each do |ch|
            matching << ch if ch[:id] == hex_ids
          end
        end
      end
      matching
    end

    def compute_other_paths
      other_paths = @game.compute_other_paths(@routes, self)
      @routes.each { |r| r.instance_variable_set(:@paths, nil) }
      other_paths
    end

    def local_connection?
      @train.local? && connection_data && connection_data[0] && connection_data[0][:left] == connection_data[0][:right]
    end
  end
end
