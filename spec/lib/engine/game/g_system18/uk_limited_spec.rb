# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::GSystem18::Game do
  describe 'UK Limited map' do
    let(:game) { described_class.new(%w[a b c], optional_rules: %i[map_UK_Limited]) }

    it 'lets an outlined white city change its city count when upgraded' do
      %w[D7 H3 H5].each do |coordinates|
        expect(game.upgrade_ignore_num_cities?(game.hex_by_id(coordinates).tile)).to be_truthy, coordinates
      end
    end
  end
end
