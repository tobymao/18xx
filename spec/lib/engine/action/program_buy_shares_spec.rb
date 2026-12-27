# frozen_string_literal: true

require 'spec_helper'

describe Engine::Action::ProgramBuyShares do
  it 'rejects an unknown share source' do
    player = Engine::Player.new(nil, 'p')
    corporation = double('corporation')

    expect do
      described_class.new(player, corporation: corporation, until_condition: 1, sources: [:unknown])
    end.to raise_error(Engine::ActionError, 'Unknown share source: unknown')
  end
end
