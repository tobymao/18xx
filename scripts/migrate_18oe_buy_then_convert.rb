# frozen_string_literal: true
# rubocop:disable all

require_relative 'scripts_helper'

DEPLOYED_AT = Integer(ENV.fetch('DEPLOYED_AT') do
  raise 'Set DEPLOYED_AT to version_epochtime from https://18xx.games/assets/version.json for this deploy'
end)

STOP_ERRORS = [SignalException, *(IRB::Abort if defined?(IRB::Abort))].freeze

$broken = {}
$skipped = []

def switch_actions(actions, first, second)
  first_idx = actions.index(first)
  second_idx = actions.index(second)

  id = second['id']
  second['id'] = first['id']
  first['id'] = id

  actions[first_idx] = second
  actions[second_idx] = first
  return [first, second]
end

# Switches the position of two blocks of actions.
# If an array of actions `[abcdeFGHIjklMNopq]` is passed with ranges `6..9` and
# `13..14` then this will modify the array order to be `[abcdeMNjklFGHIopq]`.
# @param actions [Array] Array of actions.
# @param first_block [Range] ID range of the first block of actions.
# @param second_block [Range] ID range of the second block of actions.
def switch_action_blocks(actions, first_block, second_block)
  raise RangeError if second_block.first <= first_block.last
  raise RangeError if first_block.size.zero? || second_block.size.zero?

  middle_block = (first_block.last + 1)..(second_block.first - 1)
  start_idx = actions[first_block.first]['id']
  reordered = actions[second_block] + actions[middle_block] + actions[first_block]
  reordered.each_with_index { |action, i | action['id'] = start_idx + i }
  actions[first_block.first..second_block.last] = reordered
end

# Moves an auto_actions array from one action to another. If both actions have
# auto_actions arrays then they will be switched. If neither have auto_actions
# then nothing is changed.
# @param actions [Array] Array of actions.
# @param from [Integer] Index of the action with the auto_actions.
# @param to [Integer] Index of the action to move the auto_actions to.
def move_auto_actions(actions, from, to)
  from, to = [from, to].minmax # In case from > to
  first = actions[from]
  second = actions[to]
  auto_actions1 = first['auto_actions']
  auto_actions2 = second['auto_actions']
  return if auto_actions1.nil? && auto_actions2.nil?

  if auto_actions1.nil?
    second.delete('auto_actions')
  else
    second['auto_actions'] = auto_actions1
  end
  if auto_actions2.nil?
    first.delete('auto_actions')
  else
    first['auto_actions'] = auto_actions2
  end
end

OFF_TURN_ACTIONS = %w[message end_game log].freeze
REGIONAL_SHARE_PERCENT = 25

def turn_action?(action)
  !OFF_TURN_ACTIONS.include?(action['type']) && !action['type'].start_with?('program_')
end

def played_since_deploy?(actions)
  actions.any? do |action|
    (turn_action?(action) || action['auto_actions']) && action['created_at'].to_i >= DEPLOYED_AT
  end
end

def report_skipped(game, actions)
  moves = actions.flat_map { |action| [action, *action['auto_actions']] }
  return unless moves.any? do |move|
    move['type'] == 'convert' || (move['type'] == 'buy_shares' && move['percent'] == REGIONAL_SHARE_PERCENT)
  end

  $skipped << game.id
  puts '    skipped: played since the deploy, check it by hand'
end

def same_turn?(game, action)
  game.current_entity.id == action['entity'] && !game.round.current_actions.empty?
end

def next_turn_action(queue)
  queue.index { |action, _auto| turn_action?(action) }
end

def reserve_action?(action, player)
  action['type'] == 'choose' && action['choice'] == 'reserve' && action['entity'] == player.id
end

def own_regional_bought(game, action)
  return unless action['type'] == 'buy_shares' && action['entity_type'] == 'player'

  shares = action['shares'].map { |id| game.share_by_id(id) }
  corporation = shares.first.corporation
  return if corporation.type != :regional || shares.any?(&:president)

  corporation if corporation.president?(game.player_by_id(action['entity']))
end

def step_one_purchase?(game, action, convert, player)
  return false unless action['type'] == 'buy_shares' && action['entity'] == player.id

  share = game.share_by_id(action['shares'].first)
  share.corporation.id == convert['entity'] && action['percent'] == share.percent
end

def reorder_conversion(game, convert, queue, stats)
  player = game.current_entity
  purchase_idx = next_turn_action(queue)

  unless purchase_idx
    stats[:converted_without_done] += 1
    return []
  end

  follow, = queue[purchase_idx]
  if follow['type'] == 'pass' && follow['entity'] == player.id
    queue.delete_at(purchase_idx)
    stats[:convert_done] += 1
    return [[convert, false, :reordered]]
  end

  return [[convert, false, :reordered]] unless step_one_purchase?(game, follow, convert, player)

  queue.delete_at(purchase_idx)
  follow['user'] ||= convert['user'] if convert['user']
  done_idx = next_turn_action(queue)
  unless done_idx
    stats[:bought_without_done] += 1
    return [[follow, false, :keep_open]]
  end

  done, auto = queue[done_idx]
  raise Exception, "unexpected #{done['type']} after buying #{convert['entity']}" unless
    done['type'] == 'pass' && done['entity'] == player.id

  queue[done_idx] = [done, auto, :done_after_purchase]
  stats[:convert_buy_done] += 1
  [[follow, false], [convert, false, :reordered]]
end

def missing_pass(game, corporation, purchase, auto, queue)
  return unless game.round.active_step&.pass_description == 'Pass (Convert)'

  player = game.current_entity
  following_idx = next_turn_action(queue)
  if following_idx
    following, = queue[following_idx]
    return if following['type'] == 'convert' && following['entity'] == corporation.id
    return if following['type'] == 'pass' && following['entity'] == player.id
  elsif game.corporations.any? { |regional| game.can_reserve_regional?(player, regional) }
    return
  end

  pass = Engine::Action::Pass.new(player).to_h
  pass['user'] = player.id unless auto
  pass['created_at'] = purchase['created_at']
  [pass, auto]
end

def repair(game, actions, data)
  return unless game.is_a?(Engine::Game::G18OE::Game)
  return report_skipped(game, actions) if played_since_deploy?(actions) && !Engine::Game.load(data).exception

  filtered_actions, _active_undos = game.class.filtered_actions(actions)
  queue = filtered_actions.compact.flat_map do |action|
    [[action.reject { |key, _| key == 'auto_actions' }, false]] +
      (action['auto_actions'] || []).map { |auto_action| [auto_action, true] }
  end

  stats = Hash.new(0)
  migrated = []

  until queue.empty?
    action, auto, state = queue.shift

    if action['type'] == 'convert' && state != :reordered
      queue.unshift(*reorder_conversion(game, action, queue, stats))
      next
    end

    next if state == :done_after_purchase && !same_turn?(game, action)

    corporation = own_regional_bought(game, action)
    following_idx = next_turn_action(queue)
    if corporation && following_idx && reserve_action?(queue[following_idx].first, game.current_entity)
      reservation = queue.delete_at(following_idx)
      queue.unshift(reservation, [action, auto, state])
      stats[:reservation_moved] += 1
      next
    end

    game.process_action(action).maybe_raise!
    migrated << [action, auto]
    next if !corporation || state == :keep_open

    pass = missing_pass(game, corporation, action, auto, queue)
    next unless pass

    game.process_action(pass.first).maybe_raise!
    migrated << pass
    stats[:pass_added] += 1
  end

  return if stats.empty?

  puts "    #{stats.map { |change, count| "#{change}: #{count}" }.join(', ')}"
  regroup_actions(migrated)
end

def regroup_actions(migrated)
  migrated.each_with_object([]) do |(action, auto), actions|
    if auto
      (actions.last['auto_actions'] ||= []) << action
    else
      actions << action.merge('original_id' => action['original_id'] || action['id'], 'id' => actions.size + 1)
    end
  end
end

def attempt_repair(actions, _debug, data, pry_db: false)
  game = yield
  game.instance_variable_set(:@loading, true)
  migrated = repair(game, actions, data)
  [migrated, nil] if migrated
end

def migrate_data(data, debug=true)
  begin
    data['actions'], repairs = attempt_repair(data['actions'], debug, data) do
      Engine::Game.load(data, actions: []).maybe_raise!
    end
  rescue Exception => e
    puts 'Failed to fix :(', e
    return data
  end

  # running a migration on a game without issues returns nil actions
  return unless data['actions']

  data
end

# This doesn't write to the database
def migrate_db_actions_in_mem(data, debug=false)
  original_actions = data.actions.map(&:to_h)

  begin
    actions, repairs = attempt_repair(original_actions, debug, data) do
      Engine::Game.load(data, actions: []).maybe_raise!
    end
    puts repairs
    return actions || original_actions
  rescue Exception => e
    puts 'Something went wrong', e
    #raise e

  end
  return original_actions
end

def migrate_db_actions(data, pin=nil, dry_run=false, debug=false, pry_db: false, require_pin: false)
  raise Exception, "pin is not valid" if !pin && require_pin

  puts "\nGame #{data.id}"

  original_actions = data.actions.map(&:to_h)
  begin
    actions, repairs = attempt_repair(original_actions, debug, data, pry_db: pry_db) do
      Engine::Game.load(data, actions: []).maybe_raise!
    end
    if actions && !dry_run
      DB.transaction do
        if repairs
          puts '    saving changed actions'
          repairs.each do |action|
            # Find the action index
            idx = actions.index(action)
            data.actions[idx].action = action
            data.actions[idx].save
          end
        else # Full rewrite.
          puts '    game fixed, rewriting all actions'
          Action.where(game: data).delete
          game = Engine::Game.load(data, actions: []).maybe_raise!
          # Set back to loading
          game.instance_variable_set(:@loading, true)
          actions.each do |action|
            game.process_action(action)
            game.maybe_raise!

            Action.create(
              game: data,
              user: action.key?('user') ? User[action['user']] : data.user,
              action_id: game.actions.last.id,
              action: action,
            )
          end
        end

        data.update_state_from_engine(Engine::Game.load(data, actions: actions))
        data.save_changes
      end
    end
    return actions || original_actions
  rescue *STOP_ERRORS
    raise
  rescue Exception => e
    $broken[data.id]=e
    puts e.backtrace if debug
    puts "    #{e}"
    if !dry_run
      data.refresh
      if pin == :delete || pin == :archive
        puts "    Archiving #{data.id}"
        data.archive!
      else
        if pin
          puts "    Pinning #{data.id} to #{pin}"
          data.settings['pin'] = pin
          data.save
        else
          puts "    Skipping pin (none given)"
        end
      end
    else
      puts "    Needs pinning #{data.id} to #{pin}"
    end
  end
  return original_actions
end

def migrate_json(filename, debug=true)
  puts "Loading #{filename} for migration"
  data = migrate_data(JSON.parse(File.read(filename)), debug)
  if data
    File.write(filename, JSON.pretty_generate(data))
  else
    puts 'Nothing to do, game works'
  end
end

def db_to_json(id, filename)
  game = Game[id]
  json = game.to_h(include_actions: true)

  File.write(filename, JSON.pretty_generate(json))
end

def migrate_db_to_json(id, filename)
  game = Game[id]
  json = game.to_h(include_actions: true)
  json['actions'] = migrate_db_actions(game)
  File.write(filename, JSON.pretty_generate(json))
end

def each_locked_game(games)
  games.select_map(:id).each do |id|
    DB.with_advisory_lock(:action_lock, id) do
      game = games.first(id: id)
      yield game if game
    end
  end
end

# Pass pin=:archive to archive failed games
def migrate_title(title, pin, dry_run=false, debug = false, require_pin: false)
  games = Game.order(:id).where(Sequel.pg_jsonb_op(:settings).has_key?('pin') => false, status: %w[active finished], title: title)
  each_locked_game(games) do |data|
    migrate_db_actions(data, pin, dry_run, debug, require_pin: require_pin)
  end
end

def migrate_all(pin=nil, dry_run=false, debug = false, pry_db: false, game_ids: nil, require_pin: false, status: %w[active finished])
  # can uncomment this for less noise in dev; don't commit it uncommented as
  # that breaks the script in prod
  # DB.loggers.first.level = Logger::FATAL

  where_args = {
    Sequel.pg_jsonb_op(:settings).has_key?('pin') => false,
    status: status,
  }
  where_args[:id] = game_ids if game_ids

  each_locked_game(Game.order(:id).where(**where_args)) do |data|
    migrate_db_actions(data, pin, dry_run, debug, pry_db: pry_db, require_pin: require_pin)
  end
end
