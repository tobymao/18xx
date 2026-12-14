# frozen_string_literal: true

module G18AfricaSpecHelpers
  def step
    game.round.active_step
  end

  def current
    step.current_entity
  end

  def entity_type(entity)
    return 'player' if entity.player?

    entity.company? ? 'company' : 'corporation'
  end

  def process(type, entity, **args)
    action = {
      'type' => type,
      'entity' => entity.id,
      'entity_type' => entity_type(entity),
    }
    args.each { |k, v| action[k.to_s] = v }
    game.process_action(action)
    raise game.exception if game.exception
  end
end
