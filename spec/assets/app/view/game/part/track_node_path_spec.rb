# frozen_string_literal: true

require './spec/spec_helper'

require 'view/game/part/track_node_path'

module View
  module Game
    module Part
      describe TrackNodePath do
        subject { described_class.allocate }

        describe '#calculate_regions' do
          it 'returns the center regions when the path has no start edge' do
            expect(subject.calculate_regions(nil, 3, false, false)).to eq(Base::CENTER)
          end
        end
      end
    end
  end
end
