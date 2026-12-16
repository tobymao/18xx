# frozen_string_literal: true

require 'spec_helper'
require 'view/game/corporation'
require 'view/game/company'
require 'view/game/titles/g_1858/private_railway'
require 'view/game/titles/g_1873/independent_mine'
require 'view/game/titles/g_1873/public_mine'
require 'view/game/titles/g_rolling_stock/corporation'
require 'view/game/titles/g_rolling_stock/company'

describe 'title cards' do
  def first_node(component)
    node = nil
    allow(component).to receive(:h) { |tag, props = {}, _children = nil| node ||= [tag, props] }
    component.render
    node
  end

  def corporation_card(game, corporation)
    first_node(View::Game::Corporation.new(nil, game: game, corporation: corporation))
  end

  def company_card(game, company)
    first_node(View::Game::Company.new(nil, game: game, company: company))
  end

  shared_examples 'a title card' do |card_class|
    it "renders #{card_class} with props it accepts" do
      tag, props = card
      expect(tag).to eq(card_class)
      expect { tag.new(nil, **props) }.not_to raise_error
    end
  end

  [Engine::Game::G1858::Game, Engine::Game::G1858India::Game, Engine::Game::G1858Switzerland::Game].each do |game_class|
    context "with #{game_class}" do
      let(:game) { game_class.new(%w[a b c d]) }

      context 'with a private railway' do
        let(:card) { corporation_card(game, game.minors.first) }

        it_behaves_like 'a title card', View::Game::G1858::PrivateRailway
      end

      it 'leaves public companies on the core card' do
        expect(game.corporations.map { |c| game.corporation_view(c) }.uniq).to eq([nil])
      end
    end
  end

  context 'with 1873' do
    let(:game) { Engine::Game::G1873::Game.new(%w[a b c]) }

    context 'with an independent mine' do
      let(:card) { corporation_card(game, game.minors.first) }

      it_behaves_like 'a title card', View::Game::G1873::IndependentMine
    end

    context 'with a public mining company' do
      let(:card) { corporation_card(game, game.corporations.find { |c| game.public_mine?(c) }) }

      it_behaves_like 'a title card', View::Game::G1873::PublicMine
    end

    it 'leaves railroads on the core card' do
      railroad = game.corporations.find { |c| !game.public_mine?(c) }
      expect(game.corporation_view(railroad)).to be_nil
    end
  end

  [Engine::Game::GRollingStock::Game, Engine::Game::GRollingStockStars::Game].each do |game_class|
    context "with #{game_class}" do
      let(:game) { game_class.new(%w[a b c]) }

      context 'with a corporation' do
        let(:card) { corporation_card(game, game.corporations.first) }

        it_behaves_like 'a title card', View::Game::GRollingStock::Corporation
      end

      context 'with a company' do
        let(:card) { company_card(game, game.companies.first) }

        it_behaves_like 'a title card', View::Game::GRollingStock::Company
      end
    end
  end
end
