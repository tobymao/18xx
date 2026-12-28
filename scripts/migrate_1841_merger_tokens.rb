# frozen_string_literal: true
# rubocop:disable all

require_relative 'scripts_helper'

$broken = {}

def pending_removal_info(game, pending)
  corpa, corpb = pending[:corporations]
  map_token_cnt = corpa.tokens.count(&:used) + corpb.tokens.count(&:used)
  dup_tokens = game.instance_variable_get(:@merger_dup_hexes)&.size || 0
  total_token_cnt = corpa.tokens.size + corpb.tokens.size - dup_tokens
  token_cnt = [total_token_cnt, 5].min
  unplaced_token_cnt = total_token_cnt - map_token_cnt
  max_unplaced = [unplaced_token_cnt, token_cnt - 1].min
  min_unplaced = [token_cnt - map_token_cnt, 0].max
  max_placed = token_cnt - min_unplaced
  min_placed = token_cnt - max_unplaced
  old_max = map_token_cnt - min_placed
  {
    old_total: total_token_cnt,
    old_max: old_max,
    new_max: pending[:max],
    tuscan: !!game.instance_variable_get(:@merger_tuscan),
    oo: !!pending[:oo],
    new_code_recorded: false,
  }
end

def refresh_pending_removal(game, pending_infos)
  return [nil, nil] unless game.round.respond_to?(:pending_removals)

  pending = game.round.pending_removals&.first
  return [nil, nil] unless pending

  info = pending_infos[pending.object_id]
  unless info
    info = pending_removal_info(game, pending)
    pending_infos[pending.object_id] = info
  end
  [pending, info]
end

def pending_needs_decline_pass?(pending, info)
  return false if info[:tuscan] || info[:oo]
  return false if info[:new_code_recorded]

  if info[:old_total] <= 5
    true
  else
    pending[:count] >= info[:old_max] && info[:new_max] > info[:old_max]
  end
end

def game_status(data)
  data.is_a?(Hash) ? data['status'] : data.status
end

def game_id(data)
  data.is_a?(Hash) ? data['id'] : data.id
end

def game_loads?(data, actions = nil)
  actions ||= if data.is_a?(Hash)
                data['actions'] || []
              else
                data.actions.map(&:to_h)
              end
  actions = JSON.parse(JSON.generate(actions))
  game = Engine::Game.load(data, actions: actions)
  !game.exception
rescue Exception
  false
end

def process_migration_action(game, action, single = false)
  if single
    action = Engine::Action::Base.action_from_h(action, game)
    action.id = game.current_action_id
    game.send(:process_single_action, action)
    raise game.exception if game.exception
  else
    game.process_action(action).maybe_raise!
  end
end

def add_declines(game, pending_infos, host, at, upcoming)
  changed = 0
  loop do
    pending, info = refresh_pending_removal(game, pending_infos)
    break unless pending && pending_needs_decline_pass?(pending, info)
    break unless game.active_step.is_a?(Engine::Game::G1841::Step::RemoveTokens)

    if upcoming && upcoming['entity'].to_s == pending[:entity].id.to_s &&
       upcoming['type'] == 'remove_token' && info[:old_total] <= 5
      info[:new_code_recorded] = true
      break
    end

    pass = Engine::Action::Pass.new(pending[:entity])
    pass_hash = pass.to_h.reject { |k, _| %w[id user auto_actions].include?(k) }.merge('created_at' => host['created_at'])
    (host['auto_actions'] ||= []).insert(at + changed, pass_hash)
    changed += 1
    process_migration_action(game, pass_hash, true)
  end
  changed
end

def verify_migrated!(data, actions)
  game = Engine::Game.load(data, actions: JSON.parse(JSON.generate(actions)))
  raise game.exception if game.exception
end

# Edits existing actions in place and returns only the changed actions, or nil
# if the game already loads. Raises if the game still does not load afterwards.
def attempt_repair(actions, debug, data, pry_db: false)
  if pry_db
    require 'pry-byebug'
    binding.pry
  end

  return if game_loads?(data)

  game = yield
  game.instance_variable_set(:@loading, true)
  migrated_actions = JSON.parse(JSON.generate(actions))
  filtered, = game.class.filtered_actions(migrated_actions)
  pending_infos = {}
  changed = []
  host = nil

  filtered.compact.each do |action|
    if action['type'] == 'message'
      process_migration_action(game, action)
      next
    end
    if host
      n = add_declines(game, pending_infos, host, (host['auto_actions'] || []).size, action)
      changed << host if n.positive?
    end
    autos = (action['auto_actions'] || []).dup
    process_migration_action(game, action.reject { |k, _| k == 'auto_actions' })
    host = action
    offset = 0
    autos.each_with_index do |auto, i|
      n = add_declines(game, pending_infos, host, i + offset, auto)
      changed << host if n.positive?
      offset += n
      process_migration_action(game, auto, true)
    end
    refresh_pending_removal(game, pending_infos)
  end

  if game_status(data) == 'finished' && host
    changed << host if add_declines(game, pending_infos, host, (host['auto_actions'] || []).size, nil).positive?
  end

  raise Exception, "Game #{game_id(data)} still does not load" if changed.empty?

  begin
    verify_migrated!(data, migrated_actions)
  rescue Exception => e
    raise Exception, "Game #{game_id(data)} still does not load: #{e.class}: #{e.message}"
  end

  [migrated_actions, changed.uniq]
end

def migrate_data(data, debug=true)
  begin
    result = attempt_repair(data['actions'], debug, data) do
      Engine::Game.load(data, actions: []).maybe_raise!
    end
  rescue Exception => e
    puts 'Failed to fix :(', e
    return
  end

  return unless result

  data['actions'], = result
  data
end

# This doesn't write to the database
def migrate_db_actions_in_mem(data, debug=false)
  original_actions = data.actions.map(&:to_h)

  begin
    actions, = attempt_repair(original_actions, debug, data) do
      Engine::Game.load(data, actions: []).maybe_raise!
    end
    return actions || original_actions
  rescue Exception => e
    puts 'Something went wrong', e
  end
  original_actions
end

def migrate_db_actions(data, pin=nil, dry_run=false, debug=false, pry_db: false, require_pin: false)
  raise Exception, 'pin is not valid' if !pin && require_pin

  puts "\nGame #{data.id}"

  original_actions = data.actions.map(&:to_h)
  begin
    actions, repairs = attempt_repair(original_actions, debug, data, pry_db: pry_db) do
      Engine::Game.load(data, actions: []).maybe_raise!
    end
    if actions && !dry_run
      puts '    saving changed actions'
      repairs.each do |action|
        idx = actions.index(action)
        data.actions[idx].action = action
        data.actions[idx].save
      end
    end
    return actions || original_actions
  rescue Exception => e
    $broken[data.id] = e
    puts e.backtrace if debug
    puts "    #{e}"
    if !dry_run
      if pin == :delete || pin == :archive
        puts "    Archiving #{data.id}"
        data.archive!
      elsif pin
        puts "    Pinning #{data.id} to #{pin}"
        data.settings['pin'] = pin
        data.save
      else
        puts "    Skipping pin (none given)"
      end
    else
      puts "    Needs pinning #{data.id} to #{pin}"
    end
  end
  original_actions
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

# Pass pin=:archive to archive failed games
def migrate_title(title, pin, dry_run=false, debug = false, require_pin: false)
  DB[:games].order(:id).where(Sequel.pg_jsonb_op(:settings).has_key?('pin') => false, status: %w[active finished], title: title).select(:id).paged_each(rows_per_fetch: 1) do |game|
    games = Game.eager(:user, :players, :actions).where(id: [game[:id]]).all
    games.each {|data|
      migrate_db_actions(data, pin, dry_run, debug, require_pin: require_pin)
    }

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

  DB[:games].order(:id).where(**where_args).select(:id).paged_each(rows_per_fetch: 1) do |game|
    games = Game.eager(:user, :players, :actions).where(id: [game[:id]]).all
    games.each {|data|
      migrate_db_actions(data, pin, dry_run, debug, pry_db: pry_db, require_pin: require_pin)
    }

  end
end
