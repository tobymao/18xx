# frozen_string_literal: true

require_relative '../../../round/merger'

module Engine
  module Game
    module G1832
      module Round
        class Merger < Engine::Round::Merger
          def self.round_name
            'Merger and Takeover Round'
          end

          def self.short_name
            'M & T'
          end

          def initialize(game, steps, **opts)
            @pending_players = game.players.dup
            super
          end

          def select_entities
            corporations = @game.merge_corporations.select(&:operated?).sort
            @game.players.flat_map { |player| corporations.select { |corporation| corporation.owner == player } }
          end

          def setup
            super
            next_entity!
          end

          def after_process(action)
            return if action.free?
            return if active_step

            @game.players.each(&:unpass!)
            next_entity!
          end

          def next_entity!
            until @pending_players.empty?
              entity = next_merger_entity(@pending_players.first)
              return start_turn!(entity) if entity

              @pending_players.shift
            end

            skip_steps
          end

          def force_next_entity!
            # Suppress the normal entity-change triggered by close_corporation during a merger
          end

          private

          def next_merger_entity(player)
            merge_step = @steps.find { |step| step.is_a?(G1832::Step::Merge) }

            select_entities.find do |corporation|
              corporation.owner == player &&
                !@passed_corporations.include?(corporation) &&
                !merge_step.mergeable_corporations(corporation).empty?
            end
          end

          def start_turn!(entity)
            @game.next_turn!
            @entities = select_entities
            @entity_index = @entities.index(entity)

            @steps.each(&:unpass!)
            @steps.each(&:setup)

            skip_steps
          end
        end
      end
    end
  end
end
