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

  describe 'unconditional' do
    let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
    let(:player) { game.players.first }
    let(:corporation) { game.corporations.first }

    def reload(hash)
      Engine::Action::Base.action_from_h(JSON.parse(JSON.generate(hash)), game)
    end

    it 'is kept when the action is saved and reloaded, and is described' do
      action = described_class.new(player, corporation: corporation, until_condition: 'float', unconditional: true)
      reloaded = reload(action.to_h)

      expect(reloaded.unconditional).to be(true)
      expect(reloaded.to_s).to eq("Buy #{corporation.name} from IPO until floated, unconditionally")
    end

    it 'is off for actions saved before the option existed' do
      action = described_class.new(player, corporation: corporation, until_condition: 'float')
      reloaded = reload(action.to_h.except('unconditional'))

      expect(reloaded.unconditional).to be_falsy
      expect(reloaded.to_s).to eq("Buy #{corporation.name} from IPO until floated")
    end
  end
end
