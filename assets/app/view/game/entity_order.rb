# frozen_string_literal: true

require 'lib/truncate'
require 'lib/settings'

module View
  module Game
    class EntityOrder < Snabberb::Component
      needs :round

      include Lib::Settings

      def render
        children = []

        if @round.respond_to?(:context_entities)
          context_entities = @round.context_entities.dup
          active_context_entity = @round.active_context_entity
        elsif @round.active_step.respond_to?(:context_entities)
          context_entities = @round.active_step.context_entities.dup
          active_context_entity = @round.active_step.active_context_entity
        end
        if context_entities
          children << h(EntityList, round: @round, entities: context_entities, acting_entity: active_context_entity)
        end

        entities =
          if @round.active_step.respond_to?(:override_entities)
            @round.active_step.override_entities
          else
            @round.entities
          end.dup

        current = @round.current_entity
        entities.unshift(current) if current && !entities.include?(current)

        acting_index = @round.entity_index if entities == @round.entities &&
                                              entities[@round.entity_index] == current &&
                                              entities.count(current) > 1

        children << h(EntityList, round: @round, entities: entities, acting_entity: current,
                                  acting_index: acting_index)
        h(:div, children)
      end
    end
  end
end
