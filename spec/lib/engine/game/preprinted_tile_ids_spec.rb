# frozen_string_literal: true

require './spec/spec_helper'
require './spec/support/preprinted_tile_ids'

module Engine
  describe 'preprinted tile ids' do
    let(:snapshot) { PreprintedTileIds.load_snapshot }

    it 'round trips every kind of preprinted entry through the snapshot format' do
      entries = {
        'A1' => { tile_id: 'A1-1', cities: [] },
        'B2' => { tile_id: 'B2-0', cities: [0, 1] },
        'C3' => { tile_id: 'C3-4', cities: [0] },
        'D4' => { tile_id: 'city-4', cities: [0] },
        'E5' => { tile_id: 'blank-2', cities: [] },
        'F6' => { tile_id: 'town-1', cities: [] },
      }
      encoded = PreprintedTileIds.encode_entries(entries)
      expect(PreprintedTileIds.decode_entries(encoded)).to eq(entries)
    end

    it 'reports when ids differ without a changed hex that can be named' do
      allow(PreprintedTileIds).to receive(:build_game).and_return(double('game'))
      allow(PreprintedTileIds).to receive(:encode_game).and_return('actual-ids')
      details = PreprintedTileIds.compare_title_configurations('Example', { '2' => 'expected-ids' })

      expect(details.join("\n")).to include('preprinted ids differ, but no changed hex could be named')
    end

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
