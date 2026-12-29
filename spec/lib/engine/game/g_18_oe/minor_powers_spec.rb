# frozen_string_literal: true

require 'spec_helper'
require_relative 'helpers'

describe 'G18OE minor powers (§15)' do
  include G18OESpecHelpers

  let(:game) { new_game }

  it 'shows the same power on every minor charter and private card' do
    minors = game.corporations.select { |corporation| corporation.type == :minor }
    expect(minors.size).to eq(12)

    minors.each do |minor|
      lines = minor.all_abilities.filter_map(&:description)
      expect(lines).not_to be_empty, "Minor #{minor.id} has no charter text"
      expect(game.company_by_id(minor.id).desc).to include(lines.join("\n"))
    end
  end
end
