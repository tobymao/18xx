# frozen_string_literal: true

require './spec/spec_helper'
require './spec/support/preprinted_tile_ids'

module Engine
  describe 'preprinted tile ids' do
    let(:snapshot) { PreprintedTileIds.load_snapshot }

    it 'matches the recorded ids for every non-prealpha title' do
      expected_titles = PreprintedTileIds.required_titles
      messages = (expected_titles - snapshot.keys).map do |title|
        PreprintedTileIds.missing_title_message(title)
      end
      snapshot.each do |title, expected_configs|
        meta = Engine::GAME_METAS.find { |candidate| candidate.title == title }
        next unless meta
        next if meta::DEV_STAGE == :prealpha

        details = PreprintedTileIds.compare_title_configurations(title, expected_configs)
        next if details.empty?

        messages << PreprintedTileIds.changed_title_message(title, details)
      end

      expect(messages).to be_empty, messages.join("\n\n")
    end
  end
end
