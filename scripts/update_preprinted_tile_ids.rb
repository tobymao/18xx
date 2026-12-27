# frozen_string_literal: true

require_relative '../spec/support/preprinted_tile_ids'

if ARGV.empty?
  warn 'Usage: bundle exec ruby scripts/update_preprinted_tile_ids.rb TITLE [TITLE ...]'
  exit 1
end

snapshot = PreprintedTileIds.load_snapshot
ARGV.uniq.each do |title|
  snapshot[title] = PreprintedTileIds.configurations_for_title(title)
  puts "Updated #{title.inspect} in #{PreprintedTileIds::SNAPSHOT_PATH}"
end
PreprintedTileIds.write_snapshot(snapshot)
