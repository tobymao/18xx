# frozen_string_literal: true

require_relative '../../../step/track'
require_relative 'skip_abbreviated_round'
require_relative 'tile_points'

module Engine
  module Game
    module G18OE
      module Step
        class Track < Engine::Step::Track
          include SkipAbbreviatedRound
          include TilePoints

          def actions(entity)
            actions = super
            return actions if actions.empty? || entity != current_entity || entity.company?
            return actions if brandt_removal_choices(entity).empty?

            (actions + %w[choose]).uniq
          end

          def choice_name
            'Brandt & Brandau tokens'
          end

          def choices
            brandt_removal_choices(current_entity)
          end

          def process_choose(action)
            entity = action.entity
            hex = @game.hex_by_id(action.choice)
            if !hex || !brandt_removal_choices(entity).key?(hex.id)
              raise GameError, "No Brandt & Brandau token to remove on #{action.choice}"
            end

            @game.check_reserved_train_funds!(entity, @game.brandt_removal_cost(entity, hex))
            points = @game.brandt_removal_points(hex)
            ability = @game.terrain_point_abilities(entity)[:green]
            if ability
              ability.use!
              points -= 1
            end
            @round.tile_points_used += points
            @game.remove_brandt_token!(entity, hex)
          end

          def brandt_removal_choices(entity)
            return {} if @game.brandt_hexes.empty?

            @game.brandt_hexes.each_with_object({}) do |hex, choices|
              next unless @game.brandt_blocked?(entity, hex)
              next unless @game.hex_within_national_region?(entity, hex)
              next if !@game.loading && !hex_neighbors(entity, hex)

              cost = @game.brandt_removal_cost(entity, hex)
              points = @game.brandt_removal_points(hex)
              covered = @game.terrain_point_abilities(entity).key?(:green) ? 1 : 0
              next if points - covered > remaining_tile_points(entity)
              next if cost > buying_power(entity)

              choices[hex.id] = "Remove B&B token on #{hex.id} (#{@game.format_currency(cost)}, #{points} pt)"
            end
          end

          def can_lay_tile?(entity)
            return true if @game.track_token_placeable?(entity)

            points_available = remaining_tile_points(entity)
            return false if !points_available.positive? && !@game.zero_point_tile_lays_available?(entity)

            !entity.tokens.empty? || @game.national?(entity)
          end

          def auto_actions(entity)
            return unless actions(entity).include?('lay_tile')
            return if remaining_tile_points(entity).positive?
            return if @game.track_token_placeable?(entity)
            return unless brandt_removal_choices(entity).empty?

            hexes = @game.graph_for_entity(entity).connected_hexes(entity).keys
            return if hexes.any? { |hex| available_hex(entity, hex) }

            [Engine::Action::Pass.new(entity)]
          end

          def description
            'Lay Track'
          end

          def help_view
            'G18OE::TrackHelp'
          end

          def track_help_data
            entity = current_entity
            {
              used: @round.tile_points_used,
              total: get_tile_lay(entity),
              terrain_points: @game.terrain_point_abilities(entity).keys,
              costs: @game.tile_point_costs(entity),
              right_of_way: right_of_way_available?(entity),
              red_zones: @game.national?(entity) ? @game.national_red_zones(entity) : [],
            }
          end

          def help
            data = track_help_data
            text = "#{used_track_points_text(data)}. #{track_point_costs_text(data)}"
            text = "#{text} Right-of-Way green lay: all remaining points." if data[:right_of_way]
            return text if data[:red_zones].empty?

            [text, "Red zones: #{data[:red_zones].join(', ')}"]
          end

          def tile_points_cost(operator, action)
            return super if @game.phase.tiles.include?(action.tile.color)
            raise GameError, 'Right-of-Way is not available' unless right_of_way?(operator, action.hex)

            remaining_tile_points(operator)
          end

          private

          def used_track_points_text(data)
            text = "Used #{data[:used]}/#{data[:total]} track points"
            return text if data[:terrain_points].empty?

            points = data[:terrain_points].map { |color| "1 #{color}-terrain point" }.join(' + ')
            "#{text} + #{points} (yellow lays only)"
          end

          def track_point_costs_text(data)
            costs = data[:costs]
            entries = [
              "Yellow #{costs[:yellow]}",
              "Upgrade #{costs[:upgrade]}",
            ]
            entries << "Upgrade without cities #{costs[:upgrade_without_cities]}" if costs[:upgrade_without_cities]
            entries << "Metropolis yellow #{costs[:metropolis_yellow]}"
            entries << "Metropolis upgrade #{costs[:metropolis_upgrade]}"
            "#{entries.join('; ')}."
          end
        end
      end
    end
  end
end
