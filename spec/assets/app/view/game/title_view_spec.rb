# frozen_string_literal: true

require 'spec_helper'
require 'view/game/title_view'
require 'view/game/titles/g_frost_1831/influence_arena'

describe View::Game::TitleView do
  let(:game) { Engine::Game::GFrost1831::Game.new(%w[a b c]) }
  let(:component) do
    Class.new do
      include View::Game::TitleView

      def initialize(game)
        @game = game
      end
    end.new(game)
  end

  it "finds a component in the title's view module" do
    expect(component.title_view('InfluenceArena')).to eq(View::Game::GFrost1831::InfluenceArena)
  end

  it "does not find core views outside the title's view module" do
    expect { component.title_view('Map') }.to raise_error(NameError)
  end
end
