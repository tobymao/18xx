# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G18Tokaido::Game do
  it 'does not carry the limited express D train price over to other games' do
    described_class.new(%w[a b c], optional_rules: [:limited_express])
    train = described_class.new(%w[a b c]).train_by_id('D-0')

    expect(train.price).to eq(900)
    expect(train.discount).to eq({ '4' => 200, '5' => 200, '6' => 200 })
  end
end
