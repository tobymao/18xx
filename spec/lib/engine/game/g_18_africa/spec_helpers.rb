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

  def reach_first_stock_round
    game.players.size.times do
      process('select_multiple_companies', current, companies: current.hand.first(step.cards_to_keep).map(&:id))
    end
    while game.round.is_a?(Engine::Round::Auction)
      if step.auctioning
        process('pass', current)
      else
        process('bid', current, company: game.auction_cards.first.id, price: 0)
      end
    end
  end

  def start_with_director(corporation, funds: 1000)
    card = game.companies.find { |c| c.id == "#{corporation.id}_0" }
    player = current
    game.remove_card(card)
    player.hand << card
    process('buy_company', player, company: card.id, price: card.value)
    game.bank.spend(funds, corporation) if funds.positive?
  end

  def advance
    process('pass', current)
  end

  def finish_first_stock_round
    process('pass', current) while game.round.is_a?(Engine::Round::Stock)
  end

  def seed_with(*corporation_ids, players: %w[a b c])
    (1..500).find do |i|
      g = Engine::Game::G18Africa::Game.new(players, id: i)
      corporation_ids.all? { |id| g.corporation_by_id(id) }
    end
  end
end
