# frozen_string_literal: true

require 'spec_helper'

module G1833NESpecHelpers
  def new_game(players = %w[a b c d])
    Engine::Game::G1833NE::Game.new(players, seed: 1)
  end

  def hex(id) = game.hex_by_id(id)

  def stop(hex_id)
    tile = hex(hex_id).tile
    (tile.cities + tile.offboards + tile.towns).first
  end

  def hex_line(from, to)
    previous = { hex(from) => nil }
    queue = [hex(from)]
    until queue.empty?
      current = queue.shift
      break if current.id == to

      current.neighbors.each_value do |neighbor|
        next if previous.key?(neighbor) || !neighbor.neighbors.value?(current)
        next if neighbor.id != to && !neighbor.tile.offboards.empty?

        previous[neighbor] = current
        queue << neighbor
      end
    end
    line = [hex(to)]
    line.unshift(previous[line.first]) while previous[line.first]
    line.map(&:id)
  end

  def lay_track!(lines, stops)
    edges = Hash.new { |h, k| h[k] = [] }
    lines.each do |from, to|
      hex_line(from, to).each_cons(2) do |a, b|
        edge = hex(a).neighbors.key(hex(b))
        edges[a] << edge
        edges[b] << hex(a).invert(edge)
      end
    end
    edges.each do |id, exits|
      next if stops[id] == :printed

      code = if stops[id]
               ([stops[id]] + exits.uniq.map { |edge| "path=a:#{edge},b:_0" }).join(';')
             else
               exits.each_slice(2).map(&:sort).uniq.map { |a, b| "path=a:#{a},b:#{b}" }.join(';')
             end
      hex(id).lay(Engine::Tile.from_code("B#{id}", :white, ''))
      hex(id).lay(Engine::Tile.from_code("T#{id}", :green, code))
    end
    game.clear_graph
  end

  def token!(hex_id, corporation)
    stop(hex_id).place_token(corporation, corporation.next_token, free: true, check_tokenable: false)
    game.clear_graph
  end

  def buy_train!(corporation, name)
    train = game.depot.trains.find { |t| t.name == name || t.variants.key?(name) }
    train.variant = name
    game.buy_train(corporation, train, :free)
    train
  end

  def advance_phase!(name)
    game.phase.next! until game.phase.name == name
  end

  def route_through(train, *hex_ids)
    route = Engine::Route.new(game, game.phase, train, routes: [])
    route.routes = [route]
    hex_ids.each { |id| route.touch_node(stop(id)) }
    route
  end
end
